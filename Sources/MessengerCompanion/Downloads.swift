//
//  Downloads.swift
//  MessengerCompanion
//
//  Téléchargements natifs (WKDownload) :
//    - DownloadCoordinator : unique WKDownloadDelegate, conservé fortement (singleton), suit chaque
//      téléchargement actif, choisit la destination, gère accès Téléchargements / NSSavePanel,
//      erreurs, fin, téléchargements simultanés.
//    - DownloadPaths : fonctions pures (nom de fichier, unicité, en-tête Content-Disposition, sonde d'accès).
//    - MessengerWebView : WKWebView + menu contextuel « Télécharger l'image » / « Télécharger le fichier lié ».
//
//  Confidentialité des journaux : jamais d'URL complète, de cookie, de jeton ni de nom de fichier ;
//  seulement schéma, hôte, extension, identifiants techniques et codes d'erreur.
//

import Foundation
import AppKit
import WebKit
import UserNotifications
import os

public let downloadLog = OSLog(subsystem: "com.user.messengercompanion", category: "Downloads")

// MARK: - Fonctions pures

enum DownloadsAccess: Sendable, Equatable {
    case granted
    case unavailable(domain: String, code: Int)
}

enum DownloadPaths {
    /// Nom de fichier sûr : pas de séparateur de chemin, pas de caractère de contrôle, pas de point initial.
    static func sanitize(_ name: String) -> String {
        var s = name.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
        s = s.components(separatedBy: .controlCharacters).joined()
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix(".") { s.removeFirst() }
        if s.isEmpty { return "Téléchargement" }
        if s.utf8.count > 200 {
            let ns = s as NSString
            let ext = ns.pathExtension
            let base = String(ns.deletingPathExtension.prefix(150))
            s = ext.isEmpty ? base : base + "." + ext
        }
        return s
    }

    /// Premier chemin libre : « nom.ext », « nom 2.ext », « nom 3.ext »… en évitant aussi les
    /// destinations déjà réservées par d'autres téléchargements en cours (WKDownload échoue si le fichier existe).
    static func uniqueDestination(directory: URL,
                                  filename: String,
                                  reserved: Set<String>,
                                  exists: (String) -> Bool) -> URL {
        let ns = filename as NSString
        let ext = ns.pathExtension
        let base = ns.deletingPathExtension
        var n = 1
        while n < 10_000 {
            let candidate = n == 1 ? filename : (ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            let url = directory.appendingPathComponent(candidate)
            if !reserved.contains(url.path) && !exists(url.path) { return url }
            n += 1
        }
        return directory.appendingPathComponent(UUID().uuidString + "-" + filename)
    }

    /// `Content-Disposition: attachment[; …]` (insensible à la casse).
    static func isAttachment(disposition: String?) -> Bool {
        guard let value = disposition?.trimmingCharacters(in: .whitespaces).lowercased() else { return false }
        return value == "attachment" || value.hasPrefix("attachment;") || value.hasPrefix("attachment ")
    }

    /// Sonde d'accès au dossier : la LECTURE du contenu est ce qui déclenche (si nécessaire) la demande
    /// TCC « Téléchargements ». Appel potentiellement bloquant (le temps de la réponse de l'utilisateur) :
    /// à exécuter hors du thread principal.
    nonisolated static func probeDirectory(_ directory: URL) -> DownloadsAccess {
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        } catch {
            let ns = error as NSError
            return .unavailable(domain: ns.domain, code: ns.code)
        }
        guard FileManager.default.isWritableFile(atPath: directory.path) else {
            return .unavailable(domain: "MessengerCompanion.notWritable", code: 1)
        }
        return .granted
    }
}

// MARK: - Coordinateur

@MainActor
final class DownloadCoordinator: NSObject, WKDownloadDelegate {
    static let shared = DownloadCoordinator()

    private struct Item {
        let download: WKDownload        // référence forte pendant toute la durée du téléchargement
        let origin: String
        var destination: URL?
    }

    private var items: [ObjectIdentifier: Item] = [:]

    private var reservedPaths: Set<String> {
        Set(items.values.compactMap { $0.destination?.path })
    }

    // MARK: Création

    /// À appeler dès qu'un WKDownload apparaît (didBecome…, startDownload) : affecte le délégué.
    /// WKDownload.delegate est faible : sans cette affectation, aucun callback n'est reçu et le
    /// téléchargement n'a jamais de destination.
    func adopt(_ download: WKDownload, origin: String) {
        download.delegate = self
        items[ObjectIdentifier(download)] = Item(download: download, origin: origin, destination: nil)
        Diag.event(downloadLog, "download.created",
                   "dl=\(Diag.id(download)) origin=\(origin) delegateSet=1 active=\(items.count)")
    }

    /// Démarre explicitement un téléchargement depuis une requête, avec la session du WKWebView
    /// (cookies/authentification Messenger conservés ; aucune URLSession indépendante).
    func start(_ request: URLRequest, in webView: WKWebView, origin: String) {
        guard let url = request.url, let scheme = url.scheme?.lowercased(),
              ["http", "https", "blob"].contains(scheme) else {
            Diag.event(downloadLog, "download.rejectedScheme",
                       "origin=\(origin) scheme=\(request.url?.scheme ?? "none")", type: .error)
            presentFailure(tr("Ce type de lien ne peut pas être téléchargé.", "This type of link cannot be downloaded."))
            return
        }
        Diag.event(downloadLog, "download.startRequested",
                   "origin=\(origin) scheme=\(scheme) host=\(url.host ?? "none")")
        let req = request
        Task { @MainActor in
            let download = await webView.startDownload(using: req)
            self.adopt(download, origin: origin)
        }
    }

    // MARK: WKDownloadDelegate

    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping @MainActor @Sendable (URL?) -> Void) {
        let id = ObjectIdentifier(download)
        let name = DownloadPaths.sanitize(suggestedFilename)
        let dl = Diag.id(download)   // seule valeur du WKDownload capturée par la Task
        Diag.event(downloadLog, "download.decideDestination",
                   "dl=\(dl) ext=\((name as NSString).pathExtension) mime=\(response.mimeType ?? "unknown")")

        Task { @MainActor in
            let directory = Self.downloadsDirectory()
            // Sonde hors thread principal : peut bloquer pendant l'invite TCC.
            let access = await Task.detached(priority: .userInitiated) {
                DownloadPaths.probeDirectory(directory)
            }.value

            var destination: URL?
            switch access {
            case .granted:
                let reserved = self.reservedPaths
                destination = DownloadPaths.uniqueDestination(
                    directory: directory, filename: name, reserved: reserved,
                    exists: { FileManager.default.fileExists(atPath: $0) })
                Diag.event(downloadLog, "download.destination",
                           "dl=\(dl) mode=downloadsFolder access=granted")
            case .unavailable(let domain, let code):
                Diag.event(downloadLog, "download.destination",
                           "dl=\(dl) mode=savePanel access=unavailable domain=\(domain) code=\(code)",
                           type: .error)
                destination = self.askUserForDestination(filename: name)
            }

            if let destination {
                self.items[id]?.destination = destination
            } else {
                Diag.event(downloadLog, "download.cancelledBeforeStart", "dl=\(dl)")
                self.items[id] = nil
            }
            completionHandler(destination)   // nil = annulation ; appelé exactement une fois
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        let item = items.removeValue(forKey: ObjectIdentifier(download))
        Diag.event(downloadLog, "download.finished",
                   "dl=\(Diag.id(download)) written=\(item?.destination != nil ? 1 : 0) active=\(items.count)")
        if let destination = item?.destination { notifyFinished(destination) }
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        let item = items.removeValue(forKey: ObjectIdentifier(download))
        let ns = error as NSError
        let cancelled = ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled
        Diag.event(downloadLog, "download.failed",
                   "dl=\(Diag.id(download)) domain=\(ns.domain) code=\(ns.code) cancelled=\(cancelled ? 1 : 0) hadDestination=\(item?.destination != nil ? 1 : 0) active=\(items.count)",
                   type: cancelled ? .info : .error)
        if !cancelled {
            presentFailure(tr("Le téléchargement a échoué : \(error.localizedDescription)", "The download failed: \(error.localizedDescription)"))
        }
    }

    // MARK: Destination

    private static func downloadsDirectory() -> URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads", isDirectory: true)
    }

    /// Accès direct impossible (autorisation refusée, dossier absent, non inscriptible) :
    /// vrai panneau d'enregistrement, jamais de blocage silencieux.
    private func askUserForDestination(filename: String) -> URL? {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.title = tr("Enregistrer le fichier", "Save file")
        panel.prompt = tr("Enregistrer", "Save")
        panel.message = tr("Messenger Companion ne peut pas écrire directement dans le dossier Téléchargements (autorisation refusée ou indisponible). Choisissez où enregistrer le fichier.",
               "Messenger Companion cannot write directly to the Downloads folder (permission denied or unavailable). Choose where to save the file.")
        panel.nameFieldStringValue = filename
        panel.canCreateDirectories = true
        panel.directoryURL = Self.downloadsDirectory()
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        // L'utilisateur a confirmé le remplacement dans le panneau ; WKDownload échoue si le fichier existe.
        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    // MARK: Retour utilisateur

    private func notifyFinished(_ destination: URL) {
        // Rebond de la pile Téléchargements du Dock (mécanisme standard).
        DistributedNotificationCenter.default().post(
            name: Notification.Name("com.apple.DownloadFileFinished"), object: destination.path)
        NSApp.requestUserAttention(.informationalRequest)

        let content = UNMutableNotificationContent()
        content.title = tr("Téléchargement terminé", "Download complete")
        content.body = destination.lastPathComponent
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    func presentFailure(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = tr("Téléchargement impossible", "Download failed")
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

// MARK: - WKWebView avec menu contextuel de téléchargement

/// Cible des actions de menu (objet distinct : pas de validation interne de WKWebView qui pourrait
/// désactiver les éléments).
@MainActor
final class ContextDownloadTarget: NSObject {
    weak var webView: MessengerWebView?

    @objc func downloadImage(_ sender: Any?) { webView?.startContextDownload(image: true) }
    @objc func downloadLinkedFile(_ sender: Any?) { webView?.startContextDownload(image: false) }
}

/// Reçoit, depuis un script isolé, l'image et le lien sous le curseur au moment du clic droit.
@MainActor
final class ContextMessageHandler: NSObject, WKScriptMessageHandler {
    weak var owner: MessengerWebView?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        owner?.contextImageURL = Self.url(body["img"])
        owner?.contextLinkURL = Self.url(body["link"])
    }

    private static func url(_ value: Any?) -> URL? {
        guard let string = value as? String, !string.isEmpty, let url = URL(string: string) else { return nil }
        return url
    }
}

@MainActor
final class MessengerWebView: WKWebView {
    var contextImageURL: URL?
    var contextLinkURL: URL?
    private let menuTarget = ContextDownloadTarget()
    private var messageHandler: ContextMessageHandler?

    /// Script (monde isolé, page principale) : mémorise l'image/le lien du clic droit.
    /// N'envoie que des URL d'éléments cliqués ; rien n'est journalisé.
    static let contextScript = """
    (function () {
      function abs(u) { try { return new URL(u, document.baseURI).href; } catch (e) { return null; } }
      window.addEventListener('contextmenu', function (ev) {
        var img = null, link = null;
        for (var el = ev.target; el && el.nodeType === 1; el = el.parentElement) {
          if (!img && el.tagName === 'IMG') { img = el.currentSrc || el.src || null; }
          if (!link && el.tagName === 'A' && el.href) { link = el.href; }
        }
        try {
          window.webkit.messageHandlers.mcContext.postMessage({ img: img ? abs(img) : null, link: link ? abs(link) : null });
        } catch (e) {}
      }, true);
    })();
    """

    /// À appeler AVANT la création du WKWebView : enregistre le pont dans la configuration.
    static func installContextBridge(in configuration: WKWebViewConfiguration) -> ContextMessageHandler {
        let handler = ContextMessageHandler()
        let world = WKContentWorld.world(name: "mc.contextmenu")
        configuration.userContentController.add(handler, contentWorld: world, name: "mcContext")
        configuration.userContentController.addUserScript(
            WKUserScript(source: contextScript, injectionTime: .atDocumentStart,
                         forMainFrameOnly: true, in: world))
        return handler
    }

    func attach(bridge: ContextMessageHandler) {
        messageHandler = bridge
        bridge.owner = self
        menuTarget.webView = self
    }

    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        var rewired = 0
        var identifiers: [String] = []
        for item in menu.items {
            let identifier = item.identifier?.rawValue ?? "-"
            identifiers.append(identifier)
            switch identifier {
            case "WKMenuItemIdentifierDownloadImage":
                item.target = menuTarget
                item.action = #selector(ContextDownloadTarget.downloadImage(_:))
                rewired += 1
            case "WKMenuItemIdentifierDownloadLinkedFile":
                item.target = menuTarget
                item.action = #selector(ContextDownloadTarget.downloadLinkedFile(_:))
                rewired += 1
            default:
                break
            }
        }
        Diag.event(downloadLog, "contextMenu.opened",
                   "items=\(menu.items.count) rewired=\(rewired) ids=\(identifiers.joined(separator: ","))",
                   type: .debug)
    }

    func startContextDownload(image: Bool) {
        let target = image ? contextImageURL : contextLinkURL
        Diag.event(downloadLog, "contextMenu.action",
                   "kind=\(image ? "image" : "link") hasTarget=\(target != nil ? 1 : 0) scheme=\(target?.scheme ?? "none") host=\(target?.host ?? "none")")
        guard let url = target else {
            DownloadCoordinator.shared.presentFailure(tr("Impossible de déterminer l'élément à télécharger. Refaites un clic droit sur l'élément.", "Could not determine which item to download. Right-click the item again."))
            return
        }
        DownloadCoordinator.shared.start(URLRequest(url: url), in: self,
                                         origin: image ? "contextMenu.image" : "contextMenu.link")
    }
}
