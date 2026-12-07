//
//  MessengerCompanionApp.swift
//  MessengerCompanion
//
//  Point d'entrée de l'application macOS native.
//  Utilise SwiftUI avec WebKit pour charger le service Messenger officiel.
//

import SwiftUI

@main
struct MessengerCompanionApp: App {
    @StateObject private var viewModel = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .onAppear {
                    viewModel.initialize()
                }
                .frame(minWidth: 700, minHeight: 500)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {}
            CommandGroup(after: .appTermination) {
                Button("Vérifier les mises à jour…") {
                    // Placeholder: could link to GitHub releases
                }
                .disabled(true)
            }
            CommandMenu("Messenger") {
                Button("Actualiser") {
                    viewModel.refresh()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Retour") {
                    viewModel.goBack()
                }
                .keyboardShortcut("[", modifiers: [.command])
                .disabled(!viewModel.canGoBack)

                Button("Avant") {
                    viewModel.goForward()
                }
                .keyboardShortcut("]", modifiers: [.command])
                .disabled(!viewModel.canGoForward)

                Divider()

                Button("Ouvrir dans Safari") {
                    viewModel.openInSafari()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
        }
    }
}
