//
//  SettingsView.swift
//  MessengerCompanion
//
//  Fenêtre de réglages native (scène Settings, ⌘,) organisée en onglets.
//

import SwiftUI
import WebKit

extension Notification.Name {
    static let openAccountLanguage = Notification.Name("openAccountLanguage")
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppLanguage.key) private var language = AppLanguage.system.rawValue
    @AppStorage("openInSafariFallback") private var openInSafariFallback = true
    @AppStorage(NotificationManager.enabledKey) private var notificationsEnabled = true
    @AppStorage(NotificationManager.showContentKey) private var showContent = true
    @AppStorage(NotificationManager.playSoundKey) private var playSound = true
    @AppStorage(NotificationManager.showBadgeKey) private var showBadge = true
    @State private var notificationStatus: NotificationStatus = .notRequested
    @State private var isClearing = false
    @State private var confirmClear = false

    var body: some View {
        let _ = language // redessine la fenêtre quand la langue change
        return TabView {
            generalTab
                .tabItem { Label(tr("Général", "General"), systemImage: "gearshape") }
            notificationsTab
                .tabItem { Label("Notifications", systemImage: "bell") }
            privacyTab
                .tabItem { Label(tr("Données", "Data"), systemImage: "hand.raised") }
            aboutTab
                .tabItem { Label(tr("À propos", "About"), systemImage: "info.circle") }
        }
        .frame(width: 520, height: 400)
    }

    // MARK: - Onglets

    private var generalTab: some View {
        Form {
            Section {
                Picker(tr("Langue", "Language"), selection: $language) {
                    Text(tr("Système", "System")).tag(AppLanguage.system.rawValue)
                    Text("Français").tag(AppLanguage.french.rawValue)
                    Text("English").tag(AppLanguage.english.rawValue)
                }
                .onChange(of: language) { _, value in
                    (AppLanguage(rawValue: value) ?? .system).apply()
                }
                Button(tr("Langue du compte Facebook…", "Facebook account language…")) {
                    NotificationCenter.default.post(name: .openAccountLanguage, object: nil)
                    dismiss()
                }
            } footer: {
                note(tr("Si Messenger reste dans une autre langue, changez la langue du compte Facebook. Relancez l'application pour les fenêtres système.",
                        "If Messenger stays in another language, change your Facebook account language. Relaunch the app for system dialogs."))
            }

            Section("Navigation") {
                Toggle(tr("Ouvrir les liens externes dans Safari", "Open external links in Safari"),
                       isOn: $openInSafariFallback)
            }
        }
        .formStyle(.grouped)
    }

    private var notificationsTab: some View {
        Form {
            Section {
                Toggle(tr("Activer les notifications", "Enable notifications"), isOn: $notificationsEnabled)
                    .onChange(of: notificationsEnabled) { _, enabled in
                        if enabled { requestNotificationPermissions() }
                    }
                Toggle(tr("Afficher le contenu des messages", "Show message content"), isOn: $showContent)
                    .disabled(!notificationsEnabled)
                Toggle(tr("Jouer un son", "Play a sound"), isOn: $playSound)
                    .disabled(!notificationsEnabled)
                Toggle(tr("Afficher le badge sur l'icône du Dock", "Show badge on the Dock icon"), isOn: $showBadge)
                    .onChange(of: showBadge) { _, _ in
                        NotificationManager.shared.updateBadge()
                    }
            } footer: {
                note(tr("Les notifications fonctionnent tant que l'application est ouverte, même masquée ou réduite.",
                        "Notifications work while the app is running, even hidden or minimized."))
            }

            Section {
                LabeledContent(tr("Autorisation macOS", "macOS permission")) { statusLabel }

                if notificationStatus == .granted {
                    Button(tr("Envoyer une notification de test", "Send a test notification")) {
                        NotificationManager.shared.sendTestNotification()
                    }
                    #if DEBUG
                    Button(tr("Tester le pont JavaScript", "Test the JavaScript bridge")) {
                        NotificationBridge.shared.runBridgeTest()
                    }
                    #endif
                }

                if let problem = NotificationManager.shared.detectorProblem {
                    Text(tr("Détection des messages inopérante (\(problem)) : la structure de Messenger a probablement changé.",
                            "Message detection is not working (\(problem)): Messenger's page structure has probably changed."))
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: loadNotificationStatus)
        // Actualise l'état au retour des Réglages Système.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loadNotificationStatus()
        }
    }

    private var privacyTab: some View {
        Form {
            Section {
                Button(tr("Effacer les données de navigation…", "Clear browsing data…"), role: .destructive) {
                    confirmClear = true
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(isClearing)

                if isClearing {
                    ProgressView().controlSize(.small)
                }
            } footer: {
                note(tr("Supprime les cookies et les données locales de Messenger. Vous devrez vous reconnecter.",
                        "Removes Messenger's cookies and local data. You will need to log in again."))
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(tr("Effacer les données de navigation ?", "Clear browsing data?"),
                            isPresented: $confirmClear) {
            Button(tr("Effacer", "Clear"), role: .destructive, action: clearWebsiteData)
            Button(tr("Annuler", "Cancel"), role: .cancel) {}
        }
    }

    private var aboutTab: some View {
        Form {
            Section {
                LabeledContent("Application", value: "Messenger Companion")
                LabeledContent("Version",
                               value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                LabeledContent(tr("Technologie", "Technology"), value: "SwiftUI + WebKit")
                LabeledContent(tr("Plateforme", "Platform"), value: "macOS 15+ (Apple Silicon)")
            } footer: {
                note(tr("Cette application charge le véritable service Messenger de Meta via WebKit. Elle ne stocke aucun identifiant, mot de passe ou token.",
                        "This app loads Meta's real Messenger service through WebKit. It stores no username, password or token."))
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Éléments

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch notificationStatus {
        case .granted:
            Label(tr("Accordée", "Granted"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .denied:
            Label(tr("Refusée dans les Réglages Système", "Denied in System Settings"),
                  systemImage: "xmark.circle.fill").foregroundStyle(.orange)
        case .notRequested:
            Text(tr("Non demandée", "Not requested")).foregroundStyle(.secondary)
        case .unavailable:
            Text(tr("Indisponible", "Unavailable")).foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions

    private func loadNotificationStatus() {
        Task { @MainActor in
            notificationStatus = await NotificationManager.shared.currentStatus()
        }
    }

    private func requestNotificationPermissions() {
        NotificationManager.shared.requestPermissions()
        Task { @MainActor in
            for _ in 0..<30 { // 3 secondes au plus
                try? await Task.sleep(for: .milliseconds(100))
                notificationStatus = await NotificationManager.shared.currentStatus()
                if notificationStatus != .notRequested { break }
            }
        }
    }

    private func clearWebsiteData() {
        isClearing = true
        let types: Set<String> = [
            WKWebsiteDataTypeCookies,
            WKWebsiteDataTypeLocalStorage,
            WKWebsiteDataTypeSessionStorage,
            WKWebsiteDataTypeIndexedDBDatabases,
            WKWebsiteDataTypeWebSQLDatabases
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {
            isClearing = false
        }
    }
}
