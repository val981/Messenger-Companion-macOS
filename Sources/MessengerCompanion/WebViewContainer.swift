//
//  WebViewContainer.swift
//  MessengerCompanion
//
//  Composant SwiftUI wrapping WKWebView.
//  Utilise NSViewRepresentable pour l'intégration WebKit.
//

import SwiftUI
import WebKit

struct WebViewContainer: NSViewRepresentable {
    @ObservedObject var viewModel: AppState

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()

        // IMPORTANT: Utiliser le stockage de données persistant par défaut.
        // Les cookies et sessions sont conservés entre les lancements.
        // Configuration by default is sufficient for Messenger

        let webView = WKWebView(frame: .zero, configuration: config)

        // Activer le support des cookies
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")

        // Liaison avec l'état de l'application
        viewModel.setWebView(webView)

        // Charger Messenger
        webView.load(URLRequest(url: URL(string: "https://www.messenger.com/")!))

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Pas d'action nécessaire ici - la gestion est faite via AppState
    }
}
