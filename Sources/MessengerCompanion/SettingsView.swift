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
        Form {
            Section("Données Messenger") {
                Toggle("Effacer les cookies à la fermeture", isOn: $clearCookiesOnQuit)

                Button(action: clearWebsiteData) {
                    Label("Effacer les données de navigation", systemImage: "trash")
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(isClearing)

                if isClearing {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .frame(maxWidth: .infinity)
                }
            }

            Section("Navigation") {
                Toggle("Ouvrir les liens externes dans Safari", isOn: $openInSafariFallback)
            }

            Section("À propos") {
                LabeledContent("Application", value: "Messenger Companion")
                LabeledContent("Version", value: "2.0.0")
                LabeledContent("Technologie", value: "SwiftUI + WebKit")
                Text("Cette application charge le véritable service Messenger.com via WebKit. Elle ne stocke aucun identifiant, mot de passe ou token.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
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