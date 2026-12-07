//
//  ContentView.swift
//  MessengerCompanion
//
//  Vue principale de l'application.
//  Affiche une toolbar native macOS + WKWebView occupant toute la fenêtre.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AppState
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            // === Toolbar native ===
            ToolbarView(
                canGoBack: viewModel.canGoBack,
                canGoForward: viewModel.canGoForward,
                isLoading: viewModel.isLoading,
                isMessengerLoaded: viewModel.isMessengerLoaded,
                currentURL: viewModel.currentURL?.absoluteString ?? "https://www.messenger.com/",
                onGoBack: { viewModel.goBack() },
                onGoForward: { viewModel.goForward() },
                onRefresh: { viewModel.refresh() },
                onOpenInSafari: { viewModel.openInSafari() },
                onOpenSettings: { showSettings = true }
            )

            // === Séparateur ===
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)

            // === Contenu principal : WebView toujours présent ===
            ZStack {
                WebViewContainer(viewModel: viewModel)

                // Overlay de chargement (visible uniquement pendant le chargement)
                if viewModel.isLoading && !viewModel.isMessengerLoaded {
                    loadingOverlay
                }

                // Overlay d'erreur (visible uniquement en cas d'erreur)
                if let error = viewModel.errorMessage {
                    errorOverlay(message: error)
                }
            }
        }
        .onAppear {
            viewModel.initialize()
        }
        .frame(minWidth: 900, minHeight: 620)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .frame(width: 520, height: 380)
        }
    }

    // MARK: - Loading overlay

    private var loadingOverlay: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor).opacity(0.95)

            VStack(spacing: 20) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.large)

                Text("Chargement de Messenger…")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
        }
        .transition(.opacity)
    }

    // MARK: - Error overlay

    private func errorOverlay(message: String) -> some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor).opacity(0.97)

            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 48))
                    .foregroundColor(.orange)

                Text("Connexion interrompue")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text(message)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)

                HStack(spacing: 12) {
                    Button("Réessayer") {
                        viewModel.loadMessenger()
                    }
                    .buttonStyle(.bordered)
                    .tint(.blue)
                    .keyboardShortcut("r", modifiers: [.command])

                    Button("Ouvrir dans Safari") {
                        NSWorkspace.shared.open(URL(string: "https://www.messenger.com/")!)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(40)
        }
        .transition(.opacity)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ContentView(viewModel: AppState())
}
#endif