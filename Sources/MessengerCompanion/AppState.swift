//
//  AppState.swift
//  MessengerCompanion
//
//  Gestion centralisée de l'état de l'application.
//  Gère la navigation, le chargement, les erreurs, le logging et les préférences.
//

import SwiftUI
import WebKit
import Combine
import os.log
import Network

// MARK: - Logger

import os

// Logger principal (conservé pour rétrocompatibilité)
public let appLog = OSLog(subsystem: "com.user.messengercompanion", category: "MessengerCompanion")

// Loggers distincts par catégorie pour un filtrage précis via `log stream`
public let lifecycleLog = OSLog(subsystem: "com.user.messengercompanion", category: "Lifecycle")
public let navigationLog = OSLog(subsystem: "com.user.messengercompanion", category: "Navigation")
public let webContentLog = OSLog(subsystem: "com.user.messengercompanion", category: "WebContent")
public let recoveryLog = OSLog(subsystem: "com.user.messengercompanion", category: "Recovery")
public let connectivityLog = OSLog(subsystem: "com.user.messengercompanion", category: "Connectivity")
public let configurationLog = OSLog(subsystem: "com.user.messengercompanion", category: "Configuration")

// MARK: - WebViewUIDelegate

final class WebViewUIDelegate: NSObject, WKUIDelegate {
    weak var appState: AppState?

    /// Demande de nouvelle fenêtre (target="_blank", window.open). On ne crée JAMAIS de second
    /// WKWebView : la demande est traitée ici (Safari / téléchargement / application système / navigation
    /// dans la vue courante si la préférence Safari est désactivée), puis on retourne nil.
    @MainActor
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }

        let preference = LinkRouting.openLinksInSafariPreference()
        let action = LinkRouting.decide(scheme: url.scheme, host: url.host,
                                        isLinkActivated: true,
                                        shouldPerformDownload: navigationAction.shouldPerformDownload,
                                        openLinksInSafari: preference)
        #if DEBUG
        Diag.event(webContentLog, "createWebViewWith",
                   "navType=\(navigationAction.navigationType.rawValue) targetFramePresent=\(navigationAction.targetFrame != nil ? 1 : 0) scheme=\(url.scheme ?? "none") host=\(url.host ?? "none") prefSafari=\(preference ? 1 : 0) appStateAvailable=\(appState != nil ? 1 : 0) action=\(action)")
        #endif

        switch action {
        case .download:
            DownloadCoordinator.shared.start(navigationAction.request, in: webView, origin: "createWebView")
        case .openInSafari:
            ExternalOpener.openInSafari(url, origin: "createWebView")
        case .openWithSystem:
            ExternalOpener.openWithSystem(url, origin: "createWebView")
        case .allow:
            // Préférence Safari désactivée : une page web s'ouvre dans la vue courante.
            if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                webView.load(navigationAction.request)
            }
        }
        return nil
    }

}

// MARK: - Sélecteur de fichiers (pièces jointes)
//
// Sans cette méthode, WebKit n'affiche aucun sélecteur : le clic sur l'icône « pièce jointe » ne fait rien.
extension WebViewUIDelegate {
    @MainActor
    func webView(_ webView: WKWebView,
                 runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canCreateDirectories = false
        panel.prompt = tr("Joindre", "Attach")
        NSApp.activate(ignoringOtherApps: true)
        let chosen = panel.runModal() == .OK
        Diag.event(webContentLog, "openPanel", "chosen=\(chosen ? 1 : 0) count=\(chosen ? panel.urls.count : 0)")
        completionHandler(chosen ? panel.urls : nil)   // nil = annulation ; appelé exactement une fois
    }
}

// MARK: - Media Capture Permission (WKUIDelegate extension)
extension WebViewUIDelegate {
    @MainActor
    func webView(_ webView: WKWebView,
                 requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let isHTTPS = origin.protocol == "https"
        let host = origin.host
        let isMessenger = MessagePayload.isTrustedHost(host)

        if isHTTPS && isMessenger {
            if type == .microphone {
                #if DEBUG
                os_log(.debug, log: webContentLog, "Microphone capture requested — granting .prompt (origin=%@)", host)
                #endif
                decisionHandler(.prompt)
            } else {
                #if DEBUG
                os_log(.debug, log: webContentLog, "Capture type=%@ denied for Messenger origin (camera/cameraAndMicrophone not supported)", type.rawValue)
                #endif
                decisionHandler(.deny)
            }
        } else {
            #if DEBUG
            let originDesc = "\(origin.protocol)://\(origin.host):\(origin.port)"
            os_log(.debug, log: webContentLog, "Media capture denied for non-Messenger or non-HTTPS origin: %@ (type=%@)", originDesc, type.rawValue)
            #endif
            decisionHandler(.deny)
        }
    }
}

// MARK: - WebViewNavigationDelegate

@MainActor final class WebViewNavigationDelegate: NSObject {
    weak var appState: AppState?

    override init() {
        super.init()
    }
}

// MARK: - Conformance WKNavigationDelegate
//
// Les méthodes du protocole sont réparties dans les extensions ci-dessous. WebKit n'invoque
// que les sélecteurs Objective-C EXACTS du protocole (`webView:didFinishNavigation:`, …).
// Les anciennes variantes « …withError: » à deux paramètres n'appartenaient pas au protocole :
// elles n'étaient pas appelées (leur code était éliminé du binaire release analysé).

extension WebViewNavigationDelegate: WKNavigationDelegate {}

// MARK: - WKNavigationDelegate: navigation policy
//
// IMPORTANT : le paramètre decisionHandler de decidePolicyFor navigationAction est de type
// (WKNavigationActionPolicy) -> Void. L'ancienne version déclarait (WKNavigationResponsePolicy) -> Void :
// cette méthode n'était donc PAS l'implémentation du protocole et WebKit ne l'appelait jamais
// (aucun lien intercepté, shouldPerformDownload jamais lu).
//
// Règles : voir LinkRouting.decide. Chaque chemin appelle decisionHandler exactement une fois.

extension WebViewNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let preference = LinkRouting.openLinksInSafariPreference()
        let action = LinkRouting.decide(scheme: url.scheme, host: url.host,
                                        isLinkActivated: navigationAction.navigationType == .linkActivated,
                                        shouldPerformDownload: navigationAction.shouldPerformDownload,
                                        openLinksInSafari: preference)
        #if DEBUG
        Diag.event(webContentLog, "decidePolicyForNavigationAction",
                   "navType=\(navigationAction.navigationType.rawValue) targetFramePresent=\(navigationAction.targetFrame != nil ? 1 : 0) scheme=\(url.scheme ?? "none") host=\(url.host ?? "none") shouldDownload=\(navigationAction.shouldPerformDownload ? 1 : 0) prefSafari=\(preference ? 1 : 0) appStateAvailable=\(appState != nil ? 1 : 0) action=\(action)",
                   type: .debug)
        #endif

        switch action {
        case .allow:
            decisionHandler(.allow)
        case .download:
            // WebKit crée le WKDownload ; webView(_:navigationAction:didBecome:) lui affecte son délégué.
            decisionHandler(.download)
        case .openInSafari:
            ExternalOpener.openInSafari(url, origin: "decidePolicy")
            decisionHandler(.cancel)
        case .openWithSystem:
            ExternalOpener.openWithSystem(url, origin: "decidePolicy")
            decisionHandler(.cancel)
        }
    }
}

// MARK: - WKNavigationDelegate: réponses HTTP (pièces jointes)

extension WebViewNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let http = navigationResponse.response as? HTTPURLResponse
        let isAttachment = DownloadPaths.isAttachment(
            disposition: http?.value(forHTTPHeaderField: "Content-Disposition"))
        let download = LinkRouting.shouldDownloadResponse(isAttachment: isAttachment,
                                                          canShowMIMEType: navigationResponse.canShowMIMEType,
                                                          statusCode: http?.statusCode)
        #if DEBUG
        Diag.event(webContentLog, "decidePolicyForNavigationResponse",
                   "host=\(navigationResponse.response.url?.host ?? "none") attachment=\(isAttachment ? 1 : 0) canShow=\(navigationResponse.canShowMIMEType ? 1 : 0) status=\(http?.statusCode ?? 0) mime=\(navigationResponse.response.mimeType ?? "unknown") decision=\(download ? "download" : "allow")",
                   type: .debug)
        #endif
        decisionHandler(download ? .download : .allow)
    }
}

// MARK: - WKNavigationDelegate: création des WKDownload
//
// Le WKDownloadDelegate unique est DownloadCoordinator.shared (Downloads.swift). Il DOIT être affecté
// ici : WKDownload.delegate est faible et vaut nil par défaut.

extension WebViewNavigationDelegate {
    func webView(_ webView: WKWebView,
                 navigationAction: WKNavigationAction,
                 didBecome download: WKDownload) {
        DownloadCoordinator.shared.adopt(download, origin: "navigationAction")
    }

    func webView(_ webView: WKWebView,
                 navigationResponse: WKNavigationResponse,
                 didBecome download: WKDownload) {
        DownloadCoordinator.shared.adopt(download, origin: "navigationResponse")
    }
}

// MARK: - WKNavigationDelegate: callbacks du cycle de navigation
//
// Les callbacks sont appelés par WebKit sur le thread principal et la classe est @MainActor :
// l'état est donc modifié directement (pas de saut de file), ce qui garde l'ordre des événements
// et rend les journaux « avant/après » exacts.

extension WebViewNavigationDelegate {
    fileprivate func ctx(_ webView: WKWebView) -> String {
        "wv=\(Diag.id(webView)) del=\(Diag.id(self)) host=\(webView.url?.host ?? "none")"
    }

    func webView(_ webView: WKWebView,
                 didStartProvisionalNavigation navigation: WKNavigation!) {
        guard let appState = self.appState else { return }
        let before = appState.stateSummary()
        appState.latestNavigation = navigation
        appState.isLoading = true
        appState.resetError()
        appState.resetLoadingTimeout()
        Diag.event(navigationLog, "didStartProvisionalNavigation",
                   "\(ctx(webView)) nav=\(Diag.id(navigation)) before=[\(before)] after=[\(appState.stateSummary())]")
    }

    func webView(_ webView: WKWebView,
                 didCommit navigation: WKNavigation!) {
        Diag.event(navigationLog, "didCommit", "\(ctx(webView)) nav=\(Diag.id(navigation))", type: .debug)
    }

    func webView(_ webView: WKWebView,
                 didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        Diag.event(navigationLog, "didReceiveServerRedirect", "\(ctx(webView)) nav=\(Diag.id(navigation))", type: .debug)
    }

    func webView(_ webView: WKWebView,
                 didFinish navigation: WKNavigation!) {
        guard let appState = self.appState else { return }
        let c = ctx(webView)
        // Fin d'une navigation plus ancienne que la courante : ne touche à aucun état.
        if appState.isSuperseded(navigation) {
            Diag.event(navigationLog, "didFinish.ignoredSuperseded", "\(c) nav=\(Diag.id(navigation))")
            return
        }
        let before = appState.stateSummary()
        appState.isLoading = false
        appState.loadTimeoutTimer?.invalidate()
        appState.loadTimeoutTimer = nil
        // Réinitialiser le compteur de récupération après un chargement réussi
        appState.recoveryAttemptCount = 0

        // Vérifier les URL d'approbation Facebook
        appState.facebookApprovalHandler.checkNavigationFinish(in: webView)

        if let url = webView.url {
            appState.currentURL = url
            if MessengerURLs.isMessenger(url) {
                appState.isMessengerLoaded = true
                appState.longLoadWarning = nil
            } else {
                appState.isMessengerLoaded = false
            }
        }
        appState.updateNavigationButtons()
        Diag.event(navigationLog, "didFinish",
                   "\(c) nav=\(Diag.id(navigation)) before=[\(before)] after=[\(appState.stateSummary())]")
        appState.logUserAgentOnce(webView)
    }

    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        handleNavigationFailure(webView, navigation: navigation, error: error,
                                event: "didFail", provisional: false)
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        handleNavigationFailure(webView, navigation: navigation, error: error,
                                event: "didFailProvisionalNavigation", provisional: true)
    }

    /// Traitement commun des échecs de navigation.
    /// - Échec/annulation d'une navigation plus ancienne que la courante : aucun changement d'état
    ///   (sinon on réinitialiserait le chargement d'une navigation plus récente).
    /// - Navigation courante, échec réel ou annulation (-999) : le chargement est terminé, donc
    ///   isLoading / timer / avertissement sont remis à zéro ; seule une erreur réelle affiche un message.
    fileprivate func handleNavigationFailure(_ webView: WKWebView,
                                             navigation: WKNavigation?,
                                             error: Error,
                                             event: String,
                                             provisional: Bool) {
        guard let appState = self.appState else { return }
        let ns = error as NSError
        let cancelled = ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled
        let superseded = appState.isSuperseded(navigation)
        let before = appState.stateSummary()

        if superseded {
            Diag.event(navigationLog, event,
                       "\(ctx(webView)) nav=\(Diag.id(navigation)) domain=\(ns.domain) code=\(ns.code) cancelled=\(cancelled ? 1 : 0) superseded=1 action=ignored before=[\(before)]",
                       type: .info)
            return
        }

        appState.isLoading = false
        appState.loadTimeoutTimer?.invalidate()
        appState.loadTimeoutTimer = nil
        appState.longLoadWarning = nil

        if cancelled {
            Diag.event(navigationLog, event,
                       "\(ctx(webView)) nav=\(Diag.id(navigation)) domain=\(ns.domain) code=\(ns.code) cancelled=1 superseded=0 action=loadingStateReset before=[\(before)] after=[\(appState.stateSummary())]",
                       type: .info)
            return
        }

        let errorDesc = error.localizedDescription
        if provisional {
            if ns.code == NSURLErrorNotConnectedToInternet || ns.code == NSURLErrorTimedOut {
                appState.setError(tr("Impossible de se connecter à Messenger. Vérifiez votre connexion réseau.", "Unable to connect to Messenger. Check your network connection."))
            } else {
                appState.setError(tr("Échec de la navigation: \(errorDesc)", "Navigation failed: \(errorDesc)"))
            }
        } else {
            appState.setError(tr("Erreur de chargement: \(errorDesc)", "Loading error: \(errorDesc)"))
        }
        Diag.event(navigationLog, event,
                   "\(ctx(webView)) nav=\(Diag.id(navigation)) domain=\(ns.domain) code=\(ns.code) cancelled=0 superseded=0 action=errorShown before=[\(before)] after=[\(appState.stateSummary())]",
                   type: .error)
    }

    /// Classe la méthode d'authentification avec les constantes officielles d'Apple (journalisation).
    fileprivate func authKind(_ method: String) -> String {
        switch method {
        case NSURLAuthenticationMethodServerTrust: return "serverTrust"
        case NSURLAuthenticationMethodClientCertificate: return "clientCertificate"
        case NSURLAuthenticationMethodHTTPBasic: return "httpBasic"
        case NSURLAuthenticationMethodHTTPDigest: return "httpDigest"
        case NSURLAuthenticationMethodNTLM: return "ntlm"
        case NSURLAuthenticationMethodNegotiate: return "negotiate"
        default: return "other"
        }
    }

    // Défis d'authentification.
    // L'ancienne implémentation comparait la méthode à "NSURLAuthenticationMethodServerCertificate"
    // (constante inexistante ; la vraie est NSURLAuthenticationMethodServerTrust) : tout défi reçu
    // tombait dans la branche .cancelAuthenticationChallenge.
    // Ici on journalise (méthode, hôte, port, type de proxy ; JAMAIS d'identifiants) puis on répond
    // une seule fois .performDefaultHandling = traitement par défaut de WebKit, c'est-à-dire celui
    // qui s'applique quand une app n'implémente pas cette méthode. La validation des certificats
    // reste faite par le système ; aucun URLCredential(trust:) n'est fabriqué ; aucun défi
    // inconnu n'est annulé. Son équivalence exacte avec le comportement de Safari n'est pas démontrée.
    func webView(_ webView: WKWebView,
                 didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let ps = challenge.protectionSpace
        Diag.event(navigationLog, "didReceiveAuthenticationChallenge",
                   "\(ctx(webView)) kind=\(authKind(ps.authenticationMethod)) method=\(ps.authenticationMethod) challengeHost=\(ps.host) port=\(ps.port) proxyType=\(ps.proxyType ?? "none") previousFailures=\(challenge.previousFailureCount) disposition=performDefaultHandling")
        completionHandler(.performDefaultHandling, nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Diag.event(webContentLog, "webContentProcessDidTerminate",
                   "\(ctx(webView)) state=[\(appState?.stateSummary() ?? "nil")]", type: .error)
        appState?.handleContentProcessTermination()
    }
}

// MARK: - AppState

@MainActor
final class AppState: ObservableObject {
    @Published var isLoading = false
    @Published var loadProgress: Double = 0.0
    @Published var currentURL: URL?
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var errorMessage: String?
    @Published var isMessengerLoaded = false
    @Published var loadStartTime: Date?
    var recoveryAttemptCount = 0
    let maxRecoveryAttempts = 3
    @Published var showConfirm2FAButton = false
    @Published var isConfirm2FAPending = false
    @Published var longLoadWarning: String?

    /// Préférence « Ouvrir les liens externes dans Safari » (même clé et même défaut que SettingsView).
    var openExternalLinksInSafari: Bool {
        LinkRouting.openLinksInSafariPreference()
    }

    let messengerURL = MessengerURLs.home

    private var webView: WKWebView?
    private let navigationDelegate = WebViewNavigationDelegate()
    private let uiDelegate = WebViewUIDelegate()
    private(set) var facebookApprovalHandler = FacebookApprovalHandler()
    private let notificationManager = NotificationManager.shared
    private var cancellables = Set<AnyCancellable>()
    weak var loadTimeoutTimer: Timer?
    private var webViewGeneration = 0
    private var userAgentLogged = false
    private var monitorID = "none"

    /// Dernière navigation démarrée (référence faible : ne prolonge pas sa durée de vie).
    weak var latestNavigation: WKNavigation?

    /// Vrai si une navigation plus récente, encore vivante, a démarré après `navigation`.
    func isSuperseded(_ navigation: WKNavigation?) -> Bool {
        guard let latest = latestNavigation, let navigation else { return false }
        return latest !== navigation
    }

    /// Résumé compact de l'état (avant/après chaque événement dans les logs).
    func stateSummary() -> String {
        "loading=\(isLoading ? 1 : 0) loaded=\(isMessengerLoaded ? 1 : 0) err=\(errorMessage == nil ? 0 : 1) recovery=\(recoveryAttemptCount)/\(maxRecoveryAttempts)"
    }

    /// Journalise une fois l'User-Agent réellement vu par les pages (donnée non sensible).
    func logUserAgentOnce(_ webView: WKWebView) {
        guard !userAgentLogged else { return }
        userAgentLogged = true
        let wvID = Diag.id(webView)
        webView.evaluateJavaScript("navigator.userAgent") { result, _ in
            let ua = (result as? String) ?? "unavailable"
            Diag.event(configurationLog, "navigator.userAgent", "wv=\(wvID) ua=\(ua)")
        }
    }

    // MARK: - Network connectivity monitoring
    private var pathMonitor: NWPathMonitor?
    private var pathMonitorQueue: DispatchQueue?

    // MARK: - Logging

    func log(_ level: OSLogType, _ log: OSLog, _ message: String) {
        os_log("%{public}s", log: log, type: level, message)
    }

    // MARK: - Public methods

    func initialize() {
        resetError()
        os_log(.info, log: lifecycleLog, "Application initialisée")
        startConnectivityMonitoring()
        notificationManager.requestPermissions()
    }

    // MARK: - Connectivity monitoring

    /// Compteur muté uniquement sur la file série du moniteur.
    private final class PathCounter: @unchecked Sendable {
        var count = 0
    }

    private func startConnectivityMonitoring() {
        // Une seule instance : initialize() est appelé à chaque onAppear de ContentView.
        guard pathMonitor == nil else {
            Diag.event(connectivityLog, "monitor.startIgnored", "reason=alreadyRunning monitor=\(monitorID)")
            return
        }
        let monitor = NWPathMonitor(prohibitedInterfaceTypes: [.loopback])
        let queue = DispatchQueue(label: "com.user.messengercompanion.networkmonitor")
        let id = Diag.id(monitor)
        let counter = PathCounter()
        monitorID = id

        monitor.pathUpdateHandler = { path in
            counter.count += 1
            let status: String
            switch path.status {
            case .satisfied: status = "satisfied"
            case .unsatisfied: status = "unsatisfied"
            case .requiresConnection: status = "requiresConnection"
            @unknown default: status = "unknown"
            }
            var interfaces: [String] = []
            if path.usesInterfaceType(.wifi) { interfaces.append("wifi") }
            if path.usesInterfaceType(.wiredEthernet) { interfaces.append("ethernet") }
            if path.usesInterfaceType(.cellular) { interfaces.append("cellular") }
            if path.usesInterfaceType(.other) { interfaces.append("other") }
            Diag.event(connectivityLog, "pathUpdate",
                       "monitor=\(id) callback=\(counter.count) status=\(status) interfaces=\(interfaces.joined(separator: ",")) isExpensive=\(path.isExpensive) isConstrained=\(path.isConstrained)")
        }

        monitor.start(queue: queue)
        pathMonitor = monitor
        pathMonitorQueue = queue
        Diag.event(connectivityLog, "monitor.started", "monitor=\(id)")
    }

    func setWebView(_ webView: WKWebView) {
        webViewGeneration += 1
        Diag.event(configurationLog, "setWebView",
                   "gen=\(webViewGeneration) wv=\(Diag.id(webView)) previousWV=\(Diag.id(self.webView)) appState=\(Diag.id(self)) navDelegate=\(Diag.id(navigationDelegate)) uiDelegate=\(Diag.id(uiDelegate)) persistentStore=\(webView.configuration.websiteDataStore.isPersistent ? 1 : 0) customUA=\(webView.customUserAgent ?? "nil") appNameForUA=\(webView.configuration.applicationNameForUserAgent ?? "nil")")
        self.webView = webView
        self.navigationDelegate.appState = self
        self.uiDelegate.appState = self
        self.facebookApprovalHandler.appState = self
        webView.navigationDelegate = navigationDelegate
        webView.uiDelegate = uiDelegate

        // Activer les préférences développeur
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")

        os_log(.info, log: configurationLog, "WKWebView configuré avec navigationDelegate, uiDelegate et FacebookApprovalHandler")

        #if DEBUG
        webView.isInspectable = true
        #endif
    }

    func loadMessenger() {
        resetError()
        if let webView {
            if webView.url == nil {
                os_log(.info, log: recoveryLog, "Aucune page chargée : nouveau chargement de la messagerie")
                webView.load(URLRequest(url: MessengerURLs.start))
            } else {
                os_log(.info, log: recoveryLog, "Rechargement via reload()")
                webView.reload()
            }
        } else {
            os_log(.info, log: lifecycleLog, "Aucun WebView — le chargement initial sera déclenché par la création du WebView")
        }
    }

    /// Retour à la messagerie depuis n'importe quelle page (fil, page d'erreur de Meta…).
    func goToMessages() {
        os_log(.info, log: navigationLog, "Retour à la messagerie")
        resetError()
        resetLoadingTimeout()
        webView?.load(URLRequest(url: MessengerURLs.start))
    }

    /// Ouvre, dans la fenêtre principale, le réglage de langue du compte Facebook.
    func openAccountLanguageSettings() {
        resetError()
        resetLoadingTimeout()
        webView?.window?.makeKeyAndOrderFront(nil)
        webView?.load(URLRequest(url: MessengerURLs.languageSettings))
    }

    func refresh() {
        os_log(.info, log: recoveryLog, "Actualisation")
        resetError()
        resetLoadingTimeout()
        webView?.reload()
    }

    func confirm2FA() {
        os_log(.info, log: navigationLog, "Utilisateur a confirmé 2FA — navigation vers /messages/")
        showConfirm2FAButton = false
        isConfirm2FAPending = true
        longLoadWarning = nil
        resetError()
        resetLoadingTimeout()

        // Détecter si on est sur une URL de validation bloquée
        if let currentURL = webView?.url {
            let path = currentURL.path.lowercased()
            let isValidationURL = path.contains("/login/require_confirmation") ||
                                  path.contains("/login/two_factor") ||
                                  path.contains("/approvals") ||
                                  path.contains("/checkpoint") ||
                                  path.contains("/login/confirm")

            if isValidationURL {
                // Naviguer vers /messages/ au lieu de recharger la page bloquée
                os_log(.info, log: navigationLog, "URL de validation détectée — navigation vers /messages/")
                webView?.load(URLRequest(url: MessengerURLs.start))
            } else {
                // Page normale : simple rechargement
                os_log(.info, log: navigationLog, "Rechargement de %@", currentURL.host ?? "inconnu")
                webView?.load(URLRequest(url: currentURL))
            }
        } else {
            loadMessenger()
        }
    }

    func goBack() {
        os_log(.debug, log: navigationLog, "Navigation arrière")
        webView?.goBack()
    }

    func goForward() {
        os_log(.debug, log: navigationLog, "Navigation avant")
        webView?.goForward()
    }

    func openInSafari() {
        os_log(.info, log: lifecycleLog, "Ouverture de Messenger dans Safari")
        NSWorkspace.shared.open(messengerURL)
    }

    func setError(_ message: String) {
        os_log(.info, log: recoveryLog, "setError — %@", message)
        errorMessage = message
        // Ne pas forcer isMessengerLoaded = false après un premier chargement réussi
        // Une erreur réseau transitoire ne doit pas masquer une page déjà chargée
        guard !isMessengerLoaded else { return }
        isMessengerLoaded = false
        isLoading = false
        loadTimeoutTimer?.invalidate()
        loadTimeoutTimer = nil
        longLoadWarning = nil
    }

    func resetError() {
        errorMessage = nil
    }

    func resetLoadingTimeout() {
        loadTimeoutTimer?.invalidate()
        loadTimeoutTimer = nil
        loadStartTime = Date()

        // Ne déclencher le watchdog que lors du chargement initial
        // Une fois Messenger chargé, les changements de conversation ne doivent pas déclencher d'avertissement
        guard !isMessengerLoaded else { return }

        loadTimeoutTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: false) { _ in
            Task { @MainActor in
                let elapsed = Date().timeIntervalSince(self.loadStartTime ?? Date())
                let minutes = Int(elapsed) / 60
                let seconds = Int(elapsed) % 60
                self.longLoadWarning = tr("Le chargement de Messenger dure plus de \(minutes) min \(seconds) sec. Si cela persiste, essayez d'ouvrir Messenger dans Safari.", "Messenger has been loading for more than \(minutes) min \(seconds) sec. If this persists, try opening Messenger in Safari.")
                os_log(.error, log: recoveryLog, "Chargement inhabituellement long (> 30s)")
            }
        }
    }

    func handleContentProcessTermination() {
        Diag.event(recoveryLog, "handleContentProcessTermination",
                   "wv=\(Diag.id(webView)) before=[\(stateSummary())]", type: .error)
        // Invalider le watchdog éventuellement actif
        loadTimeoutTimer?.invalidate()
        loadTimeoutTimer = nil
        // Effacer le warning de chargement long
        longLoadWarning = nil
        // Ne pas définir errorMessage : afficher un état de récupération discret
        // Ne pas forcer isMessengerLoaded = false : la page peut être déjà chargée
        // Limiter les tentatives automatiques pour éviter les boucles
        recoveryAttemptCount += 1
        os_log(.info, log: recoveryLog, "Tentative de récupération %d/%d", recoveryAttemptCount, maxRecoveryAttempts)
        if recoveryAttemptCount <= maxRecoveryAttempts {
            os_log(.info, log: webContentLog, "Rechargement automatique après terminaison WebContent")
            webView?.reload()
        } else {
            os_log(.error, log: recoveryLog, "Nombre maximal de tentatives de récupération atteint (%d)", maxRecoveryAttempts)
        }
    }

    func updateNavigationButtons() {
        if let webView = webView {
            canGoBack = webView.backForwardList.backList.count > 0
            canGoForward = webView.backForwardList.forwardList.count > 0
        }
    }

    // MARK: - Private

    private func updateProgress(from webView: WKWebView) {
        loadProgress = webView.estimatedProgress
    }
}