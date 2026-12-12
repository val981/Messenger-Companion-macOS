//
//  NotificationManager.swift
//  MessengerCompanion
//
//  Gestionnaire de notifications natives macOS via UNUserNotificationCenter.
//  Demande les permissions à l'utilisateur.
//  Signale honnêtement que Web Push est indisponible dans WKWebView.
//

import UserNotifications
import AppKit
import os

// MARK: - NotificationStatus

enum NotificationStatus {
    case notRequested
    case granted
    case denied
    case unavailable // WKWebView limitation — Web Push non disponible
}

// MARK: - NotificationManager

@MainActor
final class NotificationManager: NSObject {
    static let shared = NotificationManager()

    private let notificationLog = OSLog(subsystem: "com.user.messengercompanion", category: "Notifications")
    private let userDefaultsKey = "notificationsEnabled"
    private let permissionsRequestedKey = "notificationsPermissionsRequested"

    private var status: NotificationStatus = .notRequested
    public var hasRequestedPermissions = false

    // MARK: - Init

    override private init() {
        // Charger les préférences utilisateur
        let enabled = UserDefaults.standard.bool(forKey: userDefaultsKey)
        os_log(.debug, log: notificationLog, "Préférences notifications chargées: enabled=%d", enabled ? 1 : 0)
    }

    // MARK: - Public API

    /// Demande les permissions de notification une fois au lancement.
    @MainActor
    func requestPermissions() {
        guard !hasRequestedPermissions else { return }
        hasRequestedPermissions = true

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        center.requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let error = error {
                    os_log(.error, log: self.notificationLog, "Erreur demande permissions: %{public}s", error.localizedDescription)
                    self.status = .denied
                    return
                }

                self.status = granted ? .granted : .denied
                UserDefaults.standard.set(self.status != .denied, forKey: self.userDefaultsKey)

                if granted {
                    os_log(.info, log: self.notificationLog, "Permissions notifications accordées")
                } else {
                    os_log(.info, log: self.notificationLog, "Permissions notifications refusées par l'utilisateur")
                }
            }
        }
    }

    /// Affiche une notification de test (uniquement si permissions accordées).
    @MainActor
    func sendTestNotification() {
        guard status == .granted else {
            os_log(.info, log: notificationLog, "Impossible test notification: status=%{public}s", statusDescription)
            return
        }

        let request = UNNotificationRequest(
            identifier: "test-notification",
            content: createNotificationContent(
                title: "Messenger Companion",
                body: "Notifications activées ! Vous recevrez les messages Messenger ici.",
                badge: nil
            ),
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                os_log(.error, log: self.notificationLog, "Erreur notification test: %{public}s", error.localizedDescription)
            } else {
                os_log(.info, log: self.notificationLog, "Notification test envoyée avec succès")
            }
        }
    }

    /// Retourne le statut actuel des notifications.
    func currentStatus() async -> NotificationStatus {
        return await withCheckedContinuation { continuation in
            // Capturer avant le closure Sendable pour éviter les erreurs de capture MainActor
            let wasRequested = self.hasRequestedPermissions
            let storedStatus = self.status
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { settings in
                var result: NotificationStatus
                switch settings.authorizationStatus {
                case .authorized:
                    result = .granted
                case .denied:
                    result = .denied
                case .notDetermined, .provisional:
                    if wasRequested {
                        result = storedStatus
                    } else {
                        result = .notRequested
                    }
                @unknown default:
                    result = .notRequested
                }
                continuation.resume(returning: result)
            }
        }
    }

    /// Statut Web Push pour WKWebView (toujours `.unavailable` sur macOS).
    var pushNotificationStatus: NotificationStatus {
        return .unavailable
    }

    /// Préférence utilisateur : notifications activées.
    var isEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: userDefaultsKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: userDefaultsKey)
        }
    }

    /// Préférence : afficher le contenu des messages dans les notifications.
    var showContentInNotifications: Bool {
        get {
            UserDefaults.standard.bool(forKey: "notificationsShowContent")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "notificationsShowContent")
        }
    }

    /// Préférence : activer le son des notifications.
    var playSoundInNotifications: Bool {
        get {
            UserDefaults.standard.bool(forKey: "notificationsPlaySound")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "notificationsPlaySound")
        }
    }

    /// Préférence : afficher le badge du Dock.
    var showBadgeInDock: Bool {
        get {
            UserDefaults.standard.bool(forKey: "notificationsShowBadge")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "notificationsShowBadge")
        }
    }

    // MARK: - Helpers

    private var statusDescription: String {
        switch status {
        case .notRequested: return "not_requested"
        case .granted: return "granted"
        case .denied: return "denied"
        case .unavailable: return "unavailable"
        }
    }

    private func createNotificationContent(
        title: String,
        body: String,
        badge: Int?
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = playSoundInNotifications ? .default : nil

        if let badge = badge {
            content.badge = NSNumber(value: badge)
        }

        return content
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: (UNNotificationPresentationOptions) -> Void) {
        // Afficher les notifications même si l'application est au premier plan
        completionHandler([.banner, .sound, .badge])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let actionId = response.actionIdentifier

        if actionId == UNNotificationDefaultActionIdentifier {
            os_log(.info, log: notificationLog, "Utilisateur a cliqué sur une notification")
            // Ramener l'application au premier plan
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
            }
        }

        completionHandler()
    }
}
