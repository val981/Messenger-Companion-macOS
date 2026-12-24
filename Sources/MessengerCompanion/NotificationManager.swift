//
//  NotificationManager.swift
//  MessengerCompanion
//
//  Gestionnaire de notifications natives macOS via UNUserNotificationCenter.
//  Les messages sont détectés dans la page (voir NotificationBridge) : aucune notification
//  n'est possible quand l'application est quittée (pas de Web Push dans WKWebView).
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

    // Nouvelle clé : l'ancienne « notificationsEnabled » recopiait l'autorisation système
    // et ne reflétait pas un choix de l'utilisateur.
    nonisolated static let enabledKey = "notificationsUserEnabled"
    nonisolated static let showContentKey = "notificationsShowContent"
    nonisolated static let playSoundKey = "notificationsPlaySound"
    nonisolated static let showBadgeKey = "notificationsShowBadge"
    private nonisolated static let threadKey = "thread"

    private nonisolated let notificationLog = OSLog(subsystem: "com.user.messengercompanion", category: "Notifications")

    /// Code du dernier problème de détection (affiché dans les réglages).
    var detectorProblem: String?

    /// Nombre de conversations non lues, indiqué sur l'icône du Dock.
    private(set) var unreadCount = 0

    func setUnreadCount(_ count: Int) {
        unreadCount = max(0, min(count, 999))
        updateBadge()
    }

    /// Applique (ou retire) le badge selon le réglage ; appelé aussi quand le réglage change.
    func updateBadge() {
        let enabled = UserDefaults.standard.bool(forKey: Self.showBadgeKey)
        NSApp.dockTile.badgeLabel = (enabled && unreadCount > 0) ? String(unreadCount) : nil
    }

    private var lastDelivered: (key: String, time: TimeInterval)?

    override private init() {
        super.init()
        UserDefaults.standard.register(defaults: [
            Self.enabledKey: true,
            Self.showContentKey: true,
            Self.playSoundKey: true,
            Self.showBadgeKey: true,
        ])
    }

    // MARK: - Configuration et autorisation

    /// À appeler dès applicationDidFinishLaunching (nécessaire pour recevoir les clics).
    func configure() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Ne sollicite le système que si aucune réponse n'a encore été donnée.
    func requestPermissions() {
        configure()
        Task {
            let status = await Self.authorizationStatus()
            guard status == .notDetermined else {
                Diag.event(notificationLog, "authorization.existing", "status=\(status.rawValue)")
                return
            }
            do {
                let granted = try await Self.requestAuthorization()
                Diag.event(notificationLog, "authorization.requested", "granted=\(granted ? 1 : 0)")
            } catch {
                Diag.event(notificationLog, "authorization.failed",
                           "code=\((error as NSError).code)", type: .error)
            }
        }
    }

    func currentStatus() async -> NotificationStatus {
        switch await Self.authorizationStatus() {
        case .authorized, .provisional: return .granted
        case .denied: return .denied
        case .notDetermined: return .notRequested
        @unknown default: return .notRequested
        }
    }

    /// Statut Web Push pour WKWebView (toujours `.unavailable` sur macOS).
    var pushNotificationStatus: NotificationStatus { .unavailable }

    // MARK: - Envoi

    /// Message détecté dans Messenger.
    func present(_ payload: MessagePayload) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: Self.enabledKey) else { return }

        // Garde-fou contre un double envoi (rechargement, seconde vue).
        let key = "\(payload.threadPath ?? payload.sender)\u{1}\(payload.preview)"
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastDelivered, last.key == key, now - last.time < 5 { return }
        lastDelivered = (key, now)

        deliver(title: payload.sender,
                subtitle: payload.group,
                body: defaults.bool(forKey: Self.showContentKey) ? payload.preview : tr("Nouveau message", "New message"),
                threadPath: payload.threadPath)
    }

    /// Test 1 : notification purement native, sans Messenger.
    func sendTestNotification() {
        deliver(title: "Messenger Companion",
                subtitle: nil,
                body: tr("Test natif : les notifications macOS fonctionnent.", "Native test: macOS notifications work."),
                threadPath: nil)
    }

    /// Test 2 : confirmation que le pont JavaScript -> Swift fonctionne.
    func sendBridgeTestNotification() {
        deliver(title: "Messenger Companion",
                subtitle: nil,
                body: tr("Test du pont JavaScript → Swift réussi.", "JavaScript → Swift bridge test succeeded."),
                threadPath: nil)
    }

    private func deliver(title: String, subtitle: String?, body: String, threadPath: String?) {
        let sound = UserDefaults.standard.bool(forKey: Self.playSoundKey)
        Task {
            let status = await Self.authorizationStatus()
            guard status == .authorized || status == .provisional else {
                Diag.event(notificationLog, "notification.notAuthorized", "status=\(status.rawValue)")
                return
            }
            do {
                try await Self.add(title: title, subtitle: subtitle, body: body,
                                   threadPath: threadPath, sound: sound)
                #if DEBUG
                Diag.event(notificationLog, "notification.added")
                #endif
            } catch {
                Diag.event(notificationLog, "notification.addFailed",
                           "domain=\((error as NSError).domain) code=\((error as NSError).code)", type: .error)
            }
        }
    }

    // Appels UserNotifications hors MainActor : aucun objet non Sendable ne change d'isolation.

    private nonisolated static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private nonisolated static func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }

    private nonisolated static func add(title: String, subtitle: String?, body: String,
                                        threadPath: String?, sound: Bool) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        if let subtitle { content.subtitle = subtitle }
        content.body = body
        content.sound = sound ? .default : nil
        if let threadPath {
            content.threadIdentifier = threadPath
            content.userInfo = [threadKey: threadPath]
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try await UNUserNotificationCenter.current().add(request)
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {

    // `@escaping` est obligatoire : sans lui la méthode ne correspond pas au protocole
    // et macOS ne l'appelle jamais.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            let thread = response.notification.request.content.userInfo["thread"] as? String
            Task { @MainActor in
                NotificationBridge.shared.openConversation(thread)
            }
        }
        completionHandler()
    }
}
