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

private let appLog = OSLog(subsystem: "com.user.messengercompanion", category: "MessengerCompanion")
private let webLog = OSLog(subsystem: "com.user.messengercompanion", category: "WebKit")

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

        appState?.log(.info, webLog, "window.open demandé pour \(url.absoluteString)")

        // Si c'est une navigation vers messenger.com, la traiter dans le même WebView
        let host = url.host ?? ""
        if host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com") {
            appState?.log(.info, webLog, "Navigation interne via window.open — chargement dans le même WebView")
            webView.load(URLRequest(url: url))
            return nil
        }

        // Pour les domaines externes, ouvrir dans Safari
        appState?.log(.info, webLog, "Ouverture externe dans Safari: \(url.absoluteString)")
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

        appState?.log(.debug, webLog, "decidePolicyFor navigationAction — \(url.absoluteString)")

        // Autoriser toute la navigation Messenger
        let host = url.host ?? ""
        let isMessenger = host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com")

        // Gestion des liens externes (check stored property, not UserDefaults here)
        if !isMessenger, url.scheme == "http" || url.scheme == "https" {
            if appState?.openExternalLinksInSafari == true {
                appState?.log(.info, webLog, "Liens externes ouverts dans Safari: \(url.absoluteString)")
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
        }

        decisionHandler(.allow)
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

    @MainActor
    func webView(_ webView: WKWebView,
                 didStartProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error?) {
        appState?.log(.info, webLog, "didStartProvisionalNavigation — \(webView.url?.absoluteString ?? "inconnu")")
        appState?.isLoading = true
        appState?.resetError()
        appState?.resetLoadingTimeout()
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didCommit navigation: WKNavigation!,
                 withError error: Error?) {
        appState?.log(.debug, webLog, "didCommit — \(webView.url?.absoluteString ?? "inconnu")")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFinish navigation: WKNavigation!,
                 withError error: Error?) {
        appState?.log(.info, webLog, "didFinish — \(webView.url?.absoluteString ?? "inconnu")")
        appState?.isLoading = false
        appState?.loadTimeoutTimer?.invalidate()
        appState?.loadTimeoutTimer = nil

        if let url = webView.url {
            appState?.currentURL = url
            let host = url.host ?? ""
            if host == "www.messenger.com" || host == "messenger.com" || host.hasSuffix(".messenger.com") {
                appState?.isMessengerLoaded = true
                appState?.log(.info, webLog, "Messenger chargé avec succès: \(url.absoluteString)")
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
        appState?.log(.debug, webLog, "didReceiveServerRedirectForProvisionalNavigation — \(webView.url?.absoluteString ?? "inconnu")")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        appState?.log(.error, webLog, "didFail — \(error.localizedDescription) (code=\( (error as NSError).code ))")
        appState?.isLoading = false
        appState?.loadTimeoutTimer?.invalidate()
        appState?.loadTimeoutTimer = nil
        appState?.setError("Erreur de chargement: \(error.localizedDescription)")
    }

    @MainActor
    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        appState?.log(.error, webLog, "didFailProvisionalNavigation — \(error.localizedDescription) (code=\( (error as NSError).code ))")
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
        log(.info, appLog, "Application initialisée")
    }

    func setWebView(_ webView: WKWebView) {
        self.webView = webView
        self.navigationDelegate.appState = self
        self.uiDelegate.appState = self
        webView.navigationDelegate = navigationDelegate
        webView.uiDelegate = uiDelegate

        // Activer les préférences développeur
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")

        log(.info, appLog, "WKWebView configuré avec navigationDelegate et uiDelegate")
    }

    func loadMessenger() {
        resetError()
        log(.info, appLog, "Chargement de \(messengerURL.absoluteString)")
        webView?.load(URLRequest(url: messengerURL))
    }

    func refresh() {
        log(.info, appLog, "Actualisation")
        webView?.reload()
    }

    func goBack() {
        log(.debug, appLog, "Navigation arrière")
        webView?.goBack()
    }

    func goForward() {
        log(.debug, appLog, "Navigation avant")
        webView?.goForward()
    }

    func openInSafari() {
        log(.info, appLog, "Ouverture de Messenger dans Safari")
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
            // os_log est thread-safe, pas besoin de MainActor
            os_log("Chargement inhabituellement long (> 30s)", log: webLog, type: .error)
        }
    }

    func handleContentProcessTermination() {
        log(.error, webLog, "Processus de contenu WebKit terminé — tentative de rechargement")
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