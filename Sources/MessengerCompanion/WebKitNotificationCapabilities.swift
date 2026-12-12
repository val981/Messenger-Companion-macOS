//
//  WebKitNotificationCapabilities.swift
//  MessengerCompanion
//
//  Détecte les capacités de notifications Web dans le WKWebView actuel.
//  Sur macOS, Web Push est indisponible dans WKWebView — toujours `.unavailable`.
//

import WebKit
import os

// MARK: - WebNotificationCapability

enum WebNotificationCapability {
    case available
    case restricted
    case denied
    case unavailable // WKWebView limitation
}

// MARK: - WebKitNotificationCapabilities

/// Classe utilitaire pour détecter les capacités de notifications Web dans WKWebView.
/// Sur macOS, Web Push n'est PAS supporté dans WKWebView — c'est une limitation connue.
@MainActor
final class WebKitNotificationCapabilities {

    private let capabilityLog = OSLog(subsystem: "com.user.messengercompanion", category: "WebKitNotifications")

    /// Vérifie si le service Worker est disponible dans le WKWebView.
    func serviceWorkerAvailable(in webView: WKWebView) -> Bool {
        return false // WKWebView ne supporte pas les Service Workers
    }

    /// Vérifie si PushManager est disponible.
    func pushManagerAvailable(in webView: WKWebView) -> Bool {
        return false // WKWebView ne supporte pas PushManager
    }

    /// Vérifie la permission de notification.
    func notificationPermission(in webView: WKWebView, completion: @escaping (WebNotificationCapability) -> Void) {
        webView.evaluateJavaScript("Notification.permission") { result, error in
            if let permissionString = result as? String {
                switch permissionString {
                case "granted":
                    completion(.available)
                case "denied":
                    completion(.denied)
                case "prompt":
                    // Même si la permission est "prompt", Web Push ne fonctionnera pas
                    // dans WKWebView sur macOS
                    os_log(.debug, log: self.capabilityLog, "Notification permission=prompt mais Web Push indisponible dans WKWebView")
                    completion(.unavailable)
                default:
                    completion(.unavailable)
                }
            } else {
                completion(.unavailable)
            }
        }
    }

    /// Retourne le statut global de notifications Web pour WKWebView.
    func overallStatus() -> WebNotificationCapability {
        // Sur macOS, Web Push n'est JAMAIS disponible dans WKWebView.
        // C'est une limitation documentée par Apple.
        os_log(.info, log: capabilityLog, "Web Push indisponible dans WKWebView sur macOS — c'est une limitation connue")
        return .unavailable
    }
}
