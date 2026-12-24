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
    /// Empêche App Nap de suspendre l'observation des messages en arrière-plan.
    private var backgroundActivity: NSObjectProtocol?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationManager.shared.configure()
        backgroundActivity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Réception des nouveaux messages Messenger")

        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didHideNotification, object: nil, queue: .main) { _ in
            os_log(.info, log: appLog, "Application passe en arrière-plan (fenêtre masquée)")
        }
        nc.addObserver(forName: NSApplication.didUnhideNotification, object: nil, queue: .main) { _ in
            os_log(.info, log: appLog, "Application revient au premier plan (fenêtre réaffichée)")
        }
    }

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
            // L'application a pris en charge la réouverture : on retourne false pour empêcher le
            // traitement par défaut d'AppKit (qui peut ouvrir une fenêtre WindowGroup supplémentaire).
            return false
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

    @MainActor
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
    @State private var showAbout = false
    @AppStorage(AppLanguage.key) private var language = AppLanguage.system.rawValue

    /// Lit `language` pour que les menus se mettent à jour quand la langue change.
    private func text(_ french: String, _ english: String) -> String {
        _ = language
        return tr(french, english)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel, showAbout: $showAbout)
                .frame(minWidth: 900, minHeight: 620)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear {
                    // Connecter la fenêtre SwiftUI à l'AppDelegate
                    if let window = NSApp.mainWindow {
                        appDelegate.registerMainWindow(window)
                    }
                    // Les permissions de notification sont demandées au premier lancement
                    // (AppState.initialize()), pas seulement lors de l'activation manuelle
                    // dans les paramètres (SettingsView).
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(text("À propos de Messenger Companion", "About Messenger Companion")) {
                    showAbout = true
                }
            }
            CommandGroup(after: .appTermination) {
                Button(text("Vérifier les mises à jour…", "Check for Updates…")) {
                    // Placeholder: could link to GitHub releases
                }
                .disabled(true)
            }
            CommandMenu("Messenger") {
                Button(text("Actualiser", "Refresh")) {
                    viewModel.refresh()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button(text("Aller aux messages", "Go to Messages")) {
                    viewModel.goToMessages()
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button(text("Retour", "Back")) {
                    viewModel.goBack()
                }
                .keyboardShortcut("[", modifiers: [.command])
                .disabled(!viewModel.canGoBack)

                Button(text("Avant", "Forward")) {
                    viewModel.goForward()
                }
                .keyboardShortcut("]", modifiers: [.command])
                .disabled(!viewModel.canGoForward)

                Divider()

                Button(text("Ouvrir dans Safari", "Open in Safari")) {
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
