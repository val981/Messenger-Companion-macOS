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

// MARK: - Logger

import os

public let appLog = OSLog(subsystem: "com.user.messengercompanion", category: "MessengerCompanion")
public let webLog = OSLog(subsystem: "com.user.messengercompanion", category: "WebKit")

// MARK: - WebViewUIDelegate

final class WebViewUIDelegate: NSObject, WKUIDelegate {
    weak var appState: AppState?

    @MainActor
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {

        guard let url = navigationAction.request.url,
              let targetFrame = navigationAction.targetFrame,
              targetFrame.isMainFrame == false else {
            return nil
        }

        os_log(.info, log: webLog, "window.open demandé pour \(url.absoluteString)")

        // Charger dans le même WebView les domaines Messenger et Meta (authentification)
        let host = url.host ?? ""
        let isMessenger = host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com")
        let isMetaAuth = host == "www.facebook.com" || host == "facebook.com" || host.hasSuffix(".facebook.com")
            || host == "www.instagram.com" || host == "instagram.com" || host.hasSuffix(".instagram.com")
            || host == "accounts.google.com" || host == "oculus.com" || host.hasSuffix(".oculus.com")
            || host == "www.meta.com" || host == "meta.com" || host.hasSuffix(".meta.com")

        if isMessenger || isMetaAuth {
            os_log(.info, log: webLog, "Navigation via window.open — chargement dans le même WebView (\(host))")
            webView.load(URLRequest(url: url))
            return nil
        }

        // Pour les autres domaines externes, ouvrir dans Safari
        os_log(.info, log: webLog, "Ouverture externe dans Safari: \(url.absoluteString)")
        NSWorkspace.shared.open(url)
        return nil
    }
}

// MARK: - WebViewNavigationDelegate

final class WebViewNavigationDelegate: NSObject {
    weak var appState: AppState?

    override init() {
        super.init()
    }
}

extension WebViewNavigationDelegate: WKNavigationDelegate {

    @MainActor
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        os_log(.debug, log: webLog, "decidePolicyFor navigationAction — \(url.absoluteString)")

        // Autoriser toute la navigation Messenger et les domaines d'authentification Meta
        let host = url.host ?? ""
        let isMessenger = host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com")
        let isMetaAuth = host == "www.facebook.com" || host == "facebook.com" || host.hasSuffix(".facebook.com")
            || host == "www.instagram.com" || host == "instagram.com" || host.hasSuffix(".instagram.com")
            || host == "accounts.google.com" || host == "oculus.com" || host.hasSuffix(".oculus.com")
            || host == "www.meta.com" || host == "meta.com" || host.hasSuffix(".meta.com")

        // Gestion des liens externes (check stored property, not UserDefaults here)
        if !isMessenger && !isMetaAuth, url.scheme == "http" || url.scheme == "https" {
            if appState?.openExternalLinksInSafari == true {
                os_log(.info, log: webLog, "Liens externes ouverts dans Safari: \(url.absoluteString)")
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
        }

        decisionHandler(.allow)
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didStartProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error?) {
        os_log(.info, log: webLog, "didStartProvisionalNavigation — \(webView.url?.absoluteString ?? "inconnu")")
        appState?.isLoading = true
        appState?.resetError()
        appState?.resetLoadingTimeout()
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didCommit navigation: WKNavigation!,
                 withError error: Error?) {
        os_log(.debug, log: webLog, "didCommit — \(webView.url?.absoluteString ?? "inconnu")")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFinish navigation: WKNavigation!,
                 withError error: Error?) {
        os_log(.info, log: webLog, "didFinish — \(webView.url?.absoluteString ?? "inconnu")")
        appState?.isLoading = false
        appState?.loadTimeoutTimer?.invalidate()
        appState?.loadTimeoutTimer = nil

        if let url = webView.url {
            appState?.currentURL = url
            let host = url.host ?? ""
            if host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com") {
                appState?.isMessengerLoaded = true
                appState?.showConfirm2FAButton = false
                appState?.longLoadWarning = nil
                os_log(.info, log: webLog, "Messenger chargé avec succès: \(url.absoluteString)")
            } else {
                appState?.isMessengerLoaded = false
            }
        }
        appState?.updateNavigationButtons()
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error?) {
        os_log(.debug, log: webLog, "didReceiveServerRedirectForProvisionalNavigation — \(webView.url?.absoluteString ?? "inconnu")")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        os_log(.error, log: webLog, "didFail — \(error.localizedDescription) (code=\( (error as NSError).code ))")
        appState?.isLoading = false
        appState?.loadTimeoutTimer?.invalidate()
        appState?.loadTimeoutTimer = nil
        appState?.setError("Erreur de chargement: \(error.localizedDescription)")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        os_log(.error, log: webLog, "didFailProvisionalNavigation — \(error.localizedDescription) (code=\( (error as NSError).code ))")
        appState?.isLoading = false
        appState?.loadTimeoutTimer?.invalidate()
        appState?.loadTimeoutTimer = nil

        let nsError = error as NSError
        if nsError.code == NSURLErrorNotConnectedToInternet ||
           nsError.code == NSURLErrorTimedOut {
            appState?.setError("Impossible de se connecter à Messenger. Vérifiez votre connexion réseau.")
        } else {
            appState?.setError("Échec de la navigation: \(error.localizedDescription)")
        }
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        // Accepter les certificats SSL par défaut (comportement standard de WebKit)
        if challenge.protectionSpace.authenticationMethod == "NSURLAuthenticationMethodServerCertificate" {
            if let serverTrust = challenge.protectionSpace.serverTrust {
                let credential = URLCredential(trust: serverTrust)
                completionHandler(.performDefaultHandling, credential)
            } else {
                completionHandler(.cancelAuthenticationChallenge, nil)
            }
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }

    @MainActor
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        appState?.handleContentProcessTermination()
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType == false {
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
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
    @Published var showConfirm2FAButton = false
    @Published var longLoadWarning: String?

    // Stock property to avoid async UserDefaults access in synchronous delegate methods
    var openExternalLinksInSafari: Bool {
        UserDefaults.standard.string(forKey: "openInSafariFallback") == "true"
    }

    let messengerURL = URL(string: "https://www.messenger.com/")!

    private var webView: WKWebView?
    private let navigationDelegate = WebViewNavigationDelegate()
    private let uiDelegate = WebViewUIDelegate()
    private var cancellables = Set<AnyCancellable>()
    weak var loadTimeoutTimer: Timer?

    // MARK: - Logging

    func log(_ level: OSLogType, _ log: OSLog, _ message: String) {
        os_log("%{public}s", log: log, type: level, message)
    }

    // MARK: - Public methods

    func initialize() {
        resetError()
        os_log(.info, log: appLog, "Application initialisée")
    }

    func setWebView(_ webView: WKWebView) {
        self.webView = webView
        self.navigationDelegate.appState = self
        self.uiDelegate.appState = self
        webView.navigationDelegate = navigationDelegate
        webView.uiDelegate = uiDelegate

        // Activer les préférences développeur
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")

        os_log(.info, log: appLog, "WKWebView configuré avec navigationDelegate et uiDelegate")
    }

    func loadMessenger() {
        resetError()
        os_log(.info, log: appLog, "Chargement de \(self.messengerURL.absoluteString)")
        webView?.load(URLRequest(url: self.messengerURL))
    }

    func refresh() {
        os_log(.info, log: appLog, "Actualisation")
        resetError()
        resetLoadingTimeout()
        webView?.reload()
    }

    func confirm2FA() {
        os_log(.info, log: appLog, "Utilisateur a confirmé 2FA — rechargement de la page courante")
        showConfirm2FAButton = false
        longLoadWarning = nil
        resetError()
        resetLoadingTimeout()
        if let currentURL = webView?.url {
            os_log(.info, log: appLog, "Rechargement de \(currentURL.absoluteString)")
            webView?.load(URLRequest(url: currentURL))
        } else {
            loadMessenger()
        }
    }

    func goBack() {
        os_log(.debug, log: appLog, "Navigation arrière")
        webView?.goBack()
    }

    func goForward() {
        os_log(.debug, log: appLog, "Navigation avant")
        webView?.goForward()
    }

    func openInSafari() {
        os_log(.info, log: appLog, "Ouverture de Messenger dans Safari")
        NSWorkspace.shared.open(messengerURL)
    }

    func setError(_ message: String) {
        errorMessage = message
        isMessengerLoaded = false
        isLoading = false
        loadTimeoutTimer?.invalidate()
        loadTimeoutTimer = nil
    }

    func resetError() {
        errorMessage = nil
    }

    func resetLoadingTimeout() {
        loadTimeoutTimer?.invalidate()
        loadTimeoutTimer = nil
        loadStartTime = Date()

        // Timer de 30 secondes pour "chargement inhabituellement long"
        loadTimeoutTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: false) { _ in
            Task { @MainActor in
                let elapsed = Date().timeIntervalSince(self.loadStartTime ?? Date())
                let minutes = Int(elapsed) / 60
                let seconds = Int(elapsed) % 60
                self.longLoadWarning = "Le chargement de Messenger dure plus de \(minutes) min \(seconds) sec. Si cela persiste, essayez d'ouvrir Messenger dans Safari."
                os_log("Chargement inhabituellement long (> 30s)", log: webLog, type: .error)
            }
        }
    }

    func handleContentProcessTermination() {
        os_log(.error, log: webLog, "Processus de contenu WebKit terminé — tentative de rechargement")
        isLoading = false
        errorMessage = "Le processus Messenger a été interrompu. Rechargement..."
        isMessengerLoaded = false
        webView?.reload()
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