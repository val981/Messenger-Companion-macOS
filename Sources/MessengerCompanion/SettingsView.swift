//
//  SettingsView.swift
//  MessengerCompanion
//
//  Préférences de l'application.
//  Gestion des données WebKit et des options.
//

import SwiftUI
import WebKit

struct SettingsView: View {
    @AppStorage("clearCookiesOnQuit") private var clearCookiesOnQuit = false
    @AppStorage("openInSafariFallback") private var openInSafariFallback = true
    @State private var isClearing = false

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

                // === Section À propos ===
                Section {
                    LabeledContent("Application", value: "Messenger Companion")
                    LabeledContent("Version", value: "2.1.0")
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
        }
        .frame(minWidth: 420, minHeight: 280)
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