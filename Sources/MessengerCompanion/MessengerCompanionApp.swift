//
//  MessengerCompanionApp.swift
//  MessengerCompanion
//
//  Point d'entrée de l'application macOS native.
//  Utilise SwiftUI avec WebKit pour charger le service Messenger officiel.
//

import SwiftUI
import os

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow?

    // MARK: - Window lifecycle

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        os_log(.info, log: appLog, "Application quittée via Cmd+Q")
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            // Aucune fenêtre visible → réafficher la fenêtre principale
            if let window = mainWindow {
                window.makeKeyAndOrderFront(nil)
            } else {
                // Cas rarissime : recréer la fenêtre (ne devrait pas arriver
                // car SwiftUI gère cela automatiquement via WindowGroup)
                return true
            }
            NSApp.activate(ignoringOtherApps: true)
            return true
        }
        return true
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        // Cacher la fenêtre au lieu de la détruire
        guard let window = notification.object as? NSWindow else { return }
        window.orderOut(nil)
        os_log(.info, log: appLog, "Fenêtre fermée (bouton rouge) — session WebKit conservée")
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        mainWindow = window
    }

    // MARK: - Internal accessors

    func registerMainWindow(_ window: NSWindow) {
        mainWindow = window
        window.delegate = self
    }
}

// MARK: - @main

@main
struct MessengerCompanionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 900, minHeight: 620)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear {
                    // Connecter la fenêtre SwiftUI à l'AppDelegate
                    if let window = NSApp.mainWindow {
                        appDelegate.registerMainWindow(window)
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("À propos de Messenger Companion") {
                    NSApp.orderFrontStandardAboutPanel()
                }
            }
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

// MARK: - Previews

#if DEBUG
#Preview {
    MessengerCompanionApp()
        .environmentObject(AppState())
}
#endif