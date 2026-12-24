//
//  FacebookApprovalHandler.swift
//  MessengerCompanion
//
//  Détecte les parcours d'approbation Facebook (2FA externe)
//  et signale à AppState pour afficher le bouton de reprise.
//

import WebKit
import os

private let facebookLog = Logger(
    subsystem: "com.user.messengercompanion",
    category: "Navigation"
)

// MARK: - FacebookApprovalHandler

/// Surveille les URLs de navigation pour détecter les parcours d'approbation
/// Facebook (validation par notification sur un autre appareil).
final class FacebookApprovalHandler {
    weak var appState: AppState?

    private let validationPaths: [String] = [
        "/login/require_confirmation",
        "/login/two_factor",
        "/approvals",
        "/checkpoint",
        "/login/confirm"
    ]

    init() {}

    /// Appelé depuis `didFinish` pour analyser l'URL courante.
    @MainActor
    func checkNavigationFinish(in webView: WKWebView) {
        guard let url = webView.url else { return }

        let path = url.path.lowercased()

        let isApprovalPath = validationPaths.contains { path.contains($0) }

        if isApprovalPath {
            facebookLog.info("URL d'approbation Facebook détectée (hôte: \(url.host ?? "inconnu", privacy: .public))")
            appState?.showConfirm2FAButton = true
            appState?.isConfirm2FAPending = false
        } else {
            // Page normale (ex: /messages/ ou /inbox/)
            appState?.showConfirm2FAButton = false
            appState?.isConfirm2FAPending = false
        }
    }
}
