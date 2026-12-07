//
//  WebViewContainer.swift
//  MessengerCompanion
//
//  Composant SwiftUI wrapping WKWebView.
//  Utilise NSViewRepresentable pour l'intégration WebKit.
//  Le WKWebView est TOUJOURS créé (pas de condition sur isMessengerLoaded).
//

import SwiftUI
import WebKit

struct WebViewContainer: NSViewRepresentable {
    @ObservedObject var viewModel: AppState

    func makeNSView(context: Context) -> WKWebView {
        // Configuration de base avec stockage persistant par défaut
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore.default()
        config.preferences.setValue(true, forKey: "javaScriptEnabled")

        // Créer le WKWebView avec une frame vide — SwiftUI le dimensionnera
        let webView = WKWebView(frame: .zero, configuration: config)

        // En mode debug, permettre l'inspection via Safari Web Inspector
        #if DEBUG
        webView.isInspectable = true
        #endif

        // Lier au state de l'application
        viewModel.setWebView(webView)

        // Charger Messenger
        webView.load(URLRequest(url: URL(string: "https://www.messenger.com/")!))

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Le WKWebView est créé une seule fois dans makeNSView.
        // Les mises à jour d'état (chargement, erreur) sont gérées via AppState.
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color(nsColor: .windowBackgroundColor)
        WebViewContainer(viewModel: AppState())
    }
}
#endif