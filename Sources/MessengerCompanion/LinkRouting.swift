//
//  LinkRouting.swift
//  MessengerCompanion
//
//  Décision de routage des liens (pure, testable) et ouverture externe (Safari / système).
//
//  Règles (clics utilisateur uniquement, navigationType == .linkActivated) :
//    - vraie demande de téléchargement (shouldPerformDownload, CDN de pièces jointes) → téléchargement natif ;
//    - lien http/https → Safari (si la préférence « Ouvrir les liens externes dans Safari » est active) ;
//    - mailto: / tel: / sms: → application système associée ;
//    - tout le reste (javascript:, data:, blob:, file:, about:, navigations non cliquées, formulaires,
//      redirections serveur, requêtes JS) → laissé à WebKit (navigation interne inchangée).
//  Aucune liste blanche de domaines pour les clics : Facebook/Instagram/Messenger/Meta suivent la même règle.
//

import Foundation
import AppKit
import os

enum LinkAction: Equatable {
    case allow
    case download
    case openInSafari
    case openWithSystem
}

enum LinkRouting {
    /// Clé de la préférence réellement liée au réglage de SettingsView (@AppStorage Bool, défaut true).
    static let preferenceKey = "openInSafariFallback"

    /// Lit la préférence avec la même valeur par défaut que SettingsView (true).
    /// L'ancienne lecture `string(forKey:) == "true"` ne pouvait jamais être vraie pour un Bool
    /// stocké par @AppStorage, et valait false quand la clé n'existait pas encore.
    static func openLinksInSafariPreference(_ defaults: UserDefaults = .standard) -> Bool {
        guard let raw = defaults.object(forKey: preferenceKey) else { return true }
        if let string = raw as? String { return ["true", "1", "yes"].contains(string.lowercased()) }
        if let number = raw as? NSNumber { return number.boolValue }
        return true
    }

    /// CDN Meta qui servent les photos et pièces jointes de Messenger. Un clic utilisateur sur un
    /// lien vers ces hôtes est traité comme un téléchargement (et non comme un lien externe).
    /// Heuristique : le comportement réel du bouton « Télécharger » de Messenger n'a pas pu être observé.
    static func isAttachmentHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return host == "fbcdn.net" || host.hasSuffix(".fbcdn.net")
            || host == "fbsbx.com" || host.hasSuffix(".fbsbx.com")
    }

    static func decide(scheme: String?,
                       host: String?,
                       isLinkActivated: Bool,
                       shouldPerformDownload: Bool,
                       openLinksInSafari: Bool) -> LinkAction {
        // Un téléchargement explicite (attribut download, etc.) prime sur toute redirection vers Safari.
        if shouldPerformDownload { return .download }
        guard isLinkActivated, let scheme = scheme?.lowercased() else { return .allow }
        switch scheme {
        case "http", "https":
            if isAttachmentHost(host) { return .download }
            return openLinksInSafari ? .openInSafari : .allow
        case "mailto", "tel", "sms":
            return .openWithSystem
        default:
            return .allow
        }
    }

    /// Décision pour une réponse HTTP de navigation : télécharger si pièce jointe explicite, ou si
    /// WebKit ne sait pas afficher le type MIME (sinon échec « Frame load interrupted »).
    /// Les PDF, images, etc. affichables restent inline.
    static func shouldDownloadResponse(isAttachment: Bool, canShowMIMEType: Bool, statusCode: Int?) -> Bool {
        if isAttachment { return true }
        if let statusCode, !(200..<300).contains(statusCode) { return false }
        return !canShowMIMEType
    }
}

// MARK: - Ouverture externe

@MainActor
enum ExternalOpener {
    private static var lastKey: String?
    private static var lastTime: TimeInterval = 0
    /// Fenêtre de dédoublonnage : couvre uniquement les callbacks WebKit d'un même clic.
    static let sameEventWindow: TimeInterval = 0.3

    static func openInSafari(_ url: URL, origin: String) {
        let key = url.absoluteString
        let now = ProcessInfo.processInfo.systemUptime
        if lastKey == key, now - lastTime < sameEventWindow {
            #if DEBUG
            Diag.event(webContentLog, "link.dedupedSameEvent", "origin=\(origin) host=\(url.host ?? "none")", type: .debug)
            #endif
            return
        }
        lastKey = key
        lastTime = now

        let workspace = NSWorkspace.shared
        guard let safari = workspace.urlForApplication(withBundleIdentifier: "com.apple.Safari") else {
            #if DEBUG
            Diag.event(webContentLog, "link.safariNotFound", "origin=\(origin) fallback=defaultBrowser", type: .error)
            #endif
            _ = workspace.open(url)
            return
        }
        #if DEBUG
        Diag.event(webContentLog, "link.openInSafari.call",
                   "origin=\(origin) scheme=\(url.scheme ?? "none") host=\(url.host ?? "none")")
        #endif
        let configuration = NSWorkspace.OpenConfiguration()
        workspace.open([url], withApplicationAt: safari, configuration: configuration,
                       completionHandler: makeCompletion(url: url, origin: origin))
    }

    static func openWithSystem(_ url: URL, origin: String) {
        let ok = NSWorkspace.shared.open(url)
        #if DEBUG
        Diag.event(webContentLog, "link.openWithSystem",
                   "origin=\(origin) scheme=\(url.scheme ?? "none") result=\(ok ? "ok" : "failed")")
        #endif
    }

    /// Construit la closure hors isolation MainActor : NSWorkspace peut l'appeler sur une autre file.
    nonisolated private static func makeCompletion(url: URL, origin: String) -> @Sendable (NSRunningApplication?, (any Error)?) -> Void {
        return { app, error in
            let ok = (app != nil && error == nil)
            #if DEBUG
            Diag.event(webContentLog, "link.openInSafari.result",
                       "origin=\(origin) ok=\(ok ? 1 : 0) host=\(url.host ?? "none") error=\(error.map { String(describing: type(of: $0)) } ?? "none")",
                       type: ok ? .info : .error)
            #endif
            if !ok {
                // Ouverture dans Safari échouée : navigateur par défaut.
                Task { @MainActor in _ = NSWorkspace.shared.open(url) }
            }
        }
    }
}
