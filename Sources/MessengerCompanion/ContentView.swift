//
//  ContentView.swift
//  MessengerCompanion
//
//  Vue principale de l'application.
//  Affiche une toolbar native macOS + WKWebView occupant toute la fenêtre.
//  Design Aqua-inspired moderne.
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

            // === Contenu principal : WebView toujours présent ===
            ZStack {
                WebViewContainer(viewModel: viewModel)

                // Overlay de chargement (visible uniquement pendant le chargement)
                if viewModel.isLoading && !viewModel.isMessengerLoaded {
                    loadingOverlay(progress: viewModel.loadProgress)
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

    private func loadingOverlay(progress: Double) -> some View {
        ZStack {
            // Fond semi-transparent
            Color(nsColor: .windowBackgroundColor).opacity(0.92)

            VStack(spacing: 24) {
                // Progression circulaire
                ProgressView(value: progress, total: 1.0)
                    .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                    .scaleEffect(1.2)

                // Texte de statut
                Text("Chargement de Messenger…")
                    .font(.system(size: 14, weight: .regular, design: .default))
                    .foregroundStyle(.secondary)
            }
            .padding(32)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    // MARK: - Error overlay

    private func errorOverlay(message: String) -> some View {
        ZStack {
            // Fond semi-transparent
            Color(nsColor: .windowBackgroundColor).opacity(0.95)

            VStack(spacing: 20) {
                // Icône d'erreur
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 52))
                    .foregroundStyle(.orange)
                    .symbolRenderingMode(.multicolor)

                // Titre
                Text("Connexion interrompue")
                    .font(.system(size: 17, weight: .semibold, design: .default))
                    .foregroundStyle(.primary)

                // Message d'erreur
                Text(message)
                    .font(.system(size: 13, weight: .regular, design: .default))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.horizontal, 30)

                // Boutons d'action
                HStack(spacing: 14) {
                    Button("Réessayer") {
                        viewModel.loadMessenger()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .keyboardShortcut("r", modifiers: [.command])
                    .frame(minWidth: 110)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(
                            colors: [.blue, Color.blue.opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .cornerRadius(8)

                    Button("Ouvrir dans Safari") {
                        NSWorkspace.shared.open(URL(string: "https://www.messenger.com/")!)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .font(.system(size: 13, weight: .regular, design: .default))
                    .frame(minWidth: 130)
                    .padding(.vertical, 8)
                    .background(
                        Color(nsColor: .controlBackgroundColor)
                            .opacity(0.6)
                    )
                    .cornerRadius(8)
                }
                .padding(.horizontal, 30)
            }
            .padding(40)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ContentView(viewModel: AppState())
}
#endif
