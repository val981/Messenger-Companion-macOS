//
//  WebViewContainer.swift
//  MessengerCompanion
//
//  Composant SwiftUI wrapping WKWebView.
//  Utilise NSViewRepresentable pour l'intégration WebKit.
//  Le WKWebView est TOUJOURS créé (pas de condition sur isMessengerLoaded).
//
//  EXPÉRIENCE (désactivée par défaut) — User-Agent :
//    defaults write com.user.messengercompanion mc.experiment.userAgent safari
//  → ajoute le jeton « Version/<Safari installé> Safari/605.1.15 » à l'User-Agent,
//    exactement comme le fait Safari. Retour au comportement d'origine :
//    defaults delete com.user.messengercompanion mc.experiment.userAgent
//

import SwiftUI
import WebKit

struct WebViewContainer: NSViewRepresentable {
    @ObservedObject var viewModel: AppState

    func makeNSView(context: Context) -> WKWebView {
        // Configuration de base avec stockage persistant par défaut
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore.default()

        // Expérience d'isolation : User-Agent identique à Safari (opt-in)
        let uaMode = UserDefaults.standard.string(forKey: "mc.experiment.userAgent") ?? "default"
        if uaMode == "safari" {
            config.applicationNameForUserAgent = Self.safariApplicationName()
        }

        // Pont du menu contextuel (image / lien sous le curseur) : script en monde isolé, DOM en lecture seule.
        let contextBridge = MessengerWebView.installContextBridge(in: config)

        // Notifications : script d'observation + pont, avant la création du WKWebView.
        NotificationBridge.install(in: config)

        // Messagerie seule : masque la barre Facebook sur les pages /messages.
        MessagesOnlyScript.install(in: config)

        // Créer le WKWebView avec une frame vide — SwiftUI le dimensionnera.
        // MessengerWebView = WKWebView + menu contextuel « Télécharger l'image / le fichier lié ».
        let webView = MessengerWebView(frame: .zero, configuration: config)
        webView.attach(bridge: contextBridge)
        NotificationBridge.shared.attach(webView)

        // En mode debug, permettre l'inspection via Safari Web Inspector
        #if DEBUG
        webView.isInspectable = true
        #endif

        Diag.event(lifecycleLog, "makeNSView",
                   "wv=\(Diag.id(webView)) uaMode=\(uaMode) appNameForUA=\(config.applicationNameForUserAgent ?? "nil")")

        // Lier au state de l'application
        viewModel.setWebView(webView)

        // Charger Messenger
        webView.load(URLRequest(url: MessengerURLs.start))

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Le WKWebView est créé une seule fois dans makeNSView.
        // Les mises à jour d'état (chargement, erreur) sont gérées via AppState.
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Void) {
        // Permet de prouver (ou d'exclure) un remplacement du WebView par SwiftUI.
        Diag.event(lifecycleLog, "dismantleNSView", "wv=\(Diag.id(nsView))")
    }

    /// Jeton d'application d'après la version de Safari réellement installée.
    private static func safariApplicationName() -> String {
        let candidates = ["/Applications/Safari.app",
                          "/System/Cryptexes/App/System/Applications/Safari.app"]
        for path in candidates {
            if let version = Bundle(path: path)?.infoDictionary?["CFBundleShortVersionString"] as? String {
                return "Version/\(version) Safari/605.1.15"
            }
        }
        return "Version/18.0 Safari/605.1.15"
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
