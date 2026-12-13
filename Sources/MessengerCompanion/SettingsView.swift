//
//  SettingsView.swift
//  MessengerCompanion
//
//  Préférences de l'application.
//  Gestion des données WebKit, des options et des notifications.
//

import SwiftUI
import WebKit
import UserNotifications

struct SettingsView: View {
    @AppStorage("clearCookiesOnQuit") private var clearCookiesOnQuit = false
    @AppStorage("openInSafariFallback") private var openInSafariFallback = true
    @AppStorage(NotificationManager.enabledKey) private var notificationsEnabled = true
    @AppStorage(NotificationManager.showContentKey) private var showContent = true
    @AppStorage(NotificationManager.playSoundKey) private var playSound = true
    @AppStorage(NotificationManager.showBadgeKey) private var showBadge = false
    @State private var isClearing = false
    @State private var notificationStatus: NotificationStatus = .notRequested
    @State private var isRequestingPermissions = false

    var body: some View {
        NavigationStack {
            Form {
                // === Section Sécurité & Données ===
                Section {
                    Toggle(
                        isOn: $clearCookiesOnQuit
                    ) {
                        Label("Effacer les cookies à la fermeture", systemImage: "trash.slash")
                            .font(.body)
                    }
                    .toggleStyle(.switch)

                    Button(action: clearWebsiteData) {
                        Label("Effacer les données de navigation", systemImage: "trash")
                            .font(.body)
                    }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                    .disabled(isClearing)
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if isClearing {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 4)
                    }
                } header: {
                    Text("Données Messenger")
                        .font(.headline)
                }

                // === Section Navigation ===
                Section {
                    Toggle(
                        isOn: $openInSafariFallback
                    ) {
                        Label("Ouvrir les liens externes dans Safari", systemImage: "safari")
                            .font(.body)
                    }
                    .toggleStyle(.switch)
                } header: {
                    Text("Navigation")
                        .font(.headline)
                }

                // === Section Notifications ===
                Section {
                    // Toggle principal d'activation des notifications
                    Toggle(isOn: $notificationsEnabled) {
                        Label("Activer les notifications", systemImage: "bell")
                            .font(.body)
                    }
                    .toggleStyle(.switch)
                    .onChange(of: notificationsEnabled) { _, enabled in
                        if enabled { requestNotificationPermissions() }
                    }

                    // Indicateur de statut
                    if isRequestingPermissions {
                        HStack {
                            ProgressView()
                            Text("Demande en cours…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)
                    } else {
                        statusIndicator
                    }

                    // Bouton de notification de test
                    if notificationStatus == .granted {
                        Button(action: sendTestNotification) {
                            Label("Envoyer une notification de test", systemImage: "bell.fill")
                                .font(.body)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .padding(.top, 4)

                        #if DEBUG
                        Button("Tester le pont JavaScript") {
                            NotificationBridge.shared.runBridgeTest()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        #endif
                    }

                    if let problem = NotificationManager.shared.detectorProblem {
                        Text("Détection des messages inopérante (\(problem)) : la structure de Messenger a probablement changé.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    // Limitation Web Push
                    if NotificationManager.shared.pushNotificationStatus == .unavailable {
                        Text("Les notifications fonctionnent tant que l'application est ouverte (même masquée ou réduite), pas lorsqu'elle est quittée.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .padding(.top, 4)
                    }

                    // Sous-toggles
                    Toggle(isOn: $showContent) {
                        Label("Afficher le contenu des messages", systemImage: "text.bubble")
                            .font(.body)
                    }
                    .toggleStyle(.switch)

                    Toggle(isOn: $playSound) {
                        Label("Jouer un son de notification", systemImage: "speaker.wave.3")
                            .font(.body)
                    }
                    .toggleStyle(.switch)

                    Toggle(isOn: $showBadge) {
                        Label("Afficher le badge du Dock", systemImage: "badge")
                            .font(.body)
                    }
                    .toggleStyle(.switch)
                } header: {
                    Text("Notifications")
                        .font(.headline)
                }

                // === Section À propos ===
                Section {
                    LabeledContent("Application", value: "Messenger Companion")
                    LabeledContent("Version", value: "2.3.1")
                    LabeledContent("Technologie", value: "SwiftUI + WebKit")
                    LabeledContent("Plateforme", value: "macOS 14+ (Apple Silicon)")

                    Text("Cette application charge le véritable service Messenger.com via WebKit. Elle ne stocke aucun identifiant, mot de passe ou token.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)
                } header: {
                    Text("À propos")
                        .font(.headline)
                }
            }
            .navigationTitle("Paramètres")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") {
                        NSApp.keyWindow?.close()
                    }
                    .keyboardShortcut(.escape)
                }
            }
            .onAppear(perform: loadNotificationStatus)
        }
        .frame(minWidth: 420, minHeight: 280)
    }

    // MARK: - Status Indicator

    private var statusIndicator: some View {
        Group {
            switch notificationStatus {
            case .notRequested:
                HStack(spacing: 6) {
                    Image(systemName: "bell.slash")
                        .foregroundStyle(.secondary)
                    Text("Notifications non activées")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

            case .granted:
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Notifications activées")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

            case .denied:
                HStack(spacing: 6) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.orange)
                    Text("Notifications refusées dans les Préférences Système")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

            case .unavailable:
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                    Text("Notifications natives indisponibles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Actions

    private func loadNotificationStatus() {
        Task { @MainActor in
            notificationStatus = await NotificationManager.shared.currentStatus()
        }
    }

    private func requestNotificationPermissions() {
        isRequestingPermissions = true
        NotificationManager.shared.requestPermissions()

        // Poller le statut jusqu'à ce que la demande soit traitée
        Task { @MainActor in
            for _ in 0..<30 { // Max 3 secondes
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { break }
                notificationStatus = await NotificationManager.shared.currentStatus()
                if notificationStatus != .notRequested {
                    break
                }
            }
            isRequestingPermissions = false
        }
    }

    private func sendTestNotification() {
        NotificationManager.shared.sendTestNotification()
    }

    private func clearWebsiteData() {
        isClearing = true
        let dataStore = WKWebsiteDataStore.default()

        // Utiliser les types de données WebKit réels (API officielle)
        let dataTypes = [
            WKWebsiteDataTypeCookies,
            WKWebsiteDataTypeLocalStorage,
            WKWebsiteDataTypeSessionStorage,
            WKWebsiteDataTypeIndexedDBDatabases,
            WKWebsiteDataTypeWebSQLDatabases
        ]

        dataStore.fetchDataRecords(ofTypes: Set(dataTypes)) { records in
            print("[MessengerCompanion] \(records.count) enregistrement(s) de données trouvé(s)")

            for record in records {
                dataStore.removeData(ofTypes: Set(dataTypes), for: [record]) {
                    isClearing = false
                }
            }
        }
    }
}
