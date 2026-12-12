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
    @Binding var showAbout: Bool

    var body: some View {
        VStack(spacing: 0) {
            // === Toolbar native ===
            ToolbarView(
                canGoBack: viewModel.canGoBack,
                canGoForward: viewModel.canGoForward,
                isLoading: viewModel.isLoading,
                isMessengerLoaded: viewModel.isMessengerLoaded,
                currentURL: viewModel.currentURL?.absoluteString ?? "https://www.messenger.com/",
                showConfirm2FAButton: viewModel.showConfirm2FAButton,
                onGoBack: { viewModel.goBack() },
                onGoForward: { viewModel.goForward() },
                onRefresh: { viewModel.refresh() },
                onOpenInSafari: { viewModel.openInSafari() },
                onOpenSettings: { showSettings = true },
                onConfirm2FA: { viewModel.confirm2FA() }
            )

            // === Contenu principal : WebView toujours présent ===
            ZStack {
                WebViewContainer(viewModel: viewModel)

                // Bannière de confirmation 2FA (visible uniquement quand l'utilisateur a confirmé)
                if viewModel.showConfirm2FAButton {
                    confirm2FABanner
                }

                // Avertissement de chargement long (visible après 30s)
                if let warning = viewModel.longLoadWarning {
                    longLoadWarningOverlay(message: warning)
                }

                // Overlay de chargement (visible uniquement pendant le chargement)
                if viewModel.isLoading && !viewModel.isMessengerLoaded && viewModel.longLoadWarning == nil {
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
        .sheet(isPresented: $showAbout) {
            AboutWindow()
        }
    }

    // MARK: - 2FA Confirmation Banner

    private var confirm2FABanner: some View {
        ZStack {
            Color(nsColor: .textBackgroundColor).opacity(0.97)
        }
        .frame(height: 44)
        .overlay(
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 0.5),
            alignment: .bottom
        )
        .overlay(alignment: .center) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.badge.shield.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.blue)

                Text("J'ai confirmé sur Facebook — Continuer")
                    .font(.system(size: 13, weight: .regular, design: .default))
                    .foregroundStyle(.primary)

                Spacer()

                Button(action: { viewModel.confirm2FA() }) {
                    Text("Recharger")
                        .font(.system(size: 12, weight: .medium, design: .default))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .background(
                    LinearGradient(
                        colors: [.blue, Color.blue.opacity(0.85)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .cornerRadius(6)
                )
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Long Load Warning Overlay

    private func longLoadWarningOverlay(message: String) -> some View {
        ZStack {
            Color(nsColor: .textBackgroundColor).opacity(0.95).allowsHitTesting(false)
        }
        .frame(height: 80)
        .overlay(
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 0.5),
            alignment: .bottom
        )
        .overlay(alignment: .center) {
            VStack(spacing: 10) {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.system(size: 18))
                    .foregroundStyle(.orange)

                Text(message)
                    .font(.system(size: 12, weight: .regular, design: .default))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.horizontal, 20)

                HStack(spacing: 10) {
                    Button("Recharger") {
                        viewModel.refresh()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .font(.system(size: 12, weight: .medium, design: .default))
                    .frame(minWidth: 90)
                    .padding(.vertical, 6)
                    .background(
                        LinearGradient(
                            colors: [.blue, Color.blue.opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .cornerRadius(6)
                    )

                    Button("Ouvrir dans Safari") {
                        NSWorkspace.shared.open(URL(string: "https://www.messenger.com/")!)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12, weight: .regular, design: .default))
                    .frame(minWidth: 120)
                    .padding(.vertical, 6)
                    .background(
                        Color(nsColor: .controlBackgroundColor).opacity(0.6)
                            .cornerRadius(6)
                    )
                }
            }
            .padding(16)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    // MARK: - Loading overlay

    private func loadingOverlay(progress: Double) -> some View {
        ZStack {
            // Fond semi-transparent — ne capture pas les événements
            Color(nsColor: .windowBackgroundColor).opacity(0.92).allowsHitTesting(false)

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
            // Fond semi-transparent — ne capture pas les événements
            Color(nsColor: .windowBackgroundColor).opacity(0.95).allowsHitTesting(false)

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
    ContentView(viewModel: AppState(), showAbout: .constant(false))
}
#endif
