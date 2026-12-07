//
//  AppState.swift
//  MessengerCompanion
//
//  Gestion centralisée de l'état de l'application.
//  Gère la navigation, le chargement, les erreurs et les préférences.
//

import SwiftUI
import WebKit
import Combine

// MARK: - WebViewNavigationDelegate

final class WebViewNavigationDelegate: NSObject {
    weak var appState: AppState?

    override init() {
        super.init()
    }
}

@MainActor
extension WebViewNavigationDelegate: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        // Allow all messenger.com navigation
        let isMessenger = url.host == "www.messenger.com" || url.host == "messenger.com"

        // Handle external links - open in Safari
        if !isMessenger, url.scheme == "http" || url.scheme == "https" {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType == false {
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView,
                 didStartProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error?) {
        appState?.isLoading = true
        appState?.resetError()
    }

    func webView(_ webView: WKWebView,
                 didFinish navigation: WKNavigation!,
                 withError error: Error?) {
        appState?.isLoading = false
        if let url = webView.url {
            appState?.currentURL = url
            if url.host == "www.messenger.com" || url.host == "messenger.com" {
                appState?.isMessengerLoaded = true
            }
        }
        appState?.updateNavigationButtons()
    }

    func webView(_ webView: WKWebView,
                 didFail navigation: WKNavigation!,
                 withError error: Error) {
        appState?.isLoading = false
        appState?.setError("Erreur de chargement: \(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        appState?.isLoading = false
        let nsError = error as NSError
        if nsError.code == NSURLErrorNotConnectedToInternet ||
           nsError.code == NSURLErrorTimedOut {
            appState?.setError("Impossible de se connecter à Messenger. Vérifiez votre connexion réseau.")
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

    let messengerURL = URL(string: "https://www.messenger.com/")!
    private var webView: WKWebView?
    private let navigationDelegate = WebViewNavigationDelegate()
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Public methods

    func initialize() {
        resetError()
    }

    func setWebView(_ webView: WKWebView) {
        self.webView = webView
        self.navigationDelegate.appState = self
        webView.navigationDelegate = navigationDelegate
    }

    func loadMessenger() {
        resetError()
        webView?.load(URLRequest(url: messengerURL))
    }

    func refresh() {
        webView?.reload()
    }

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func openInSafari() {
        NSWorkspace.shared.open(messengerURL)
    }

    func setError(_ message: String) {
        errorMessage = message
        isMessengerLoaded = false
    }

    func resetError() {
        errorMessage = nil
    }

    // MARK: - Private

    func updateNavigationButtons() {
        if let webView = webView {
            canGoBack = webView.backForwardList.backList.count > 0
            canGoForward = webView.backForwardList.forwardList.count > 0
        }
    }
}
