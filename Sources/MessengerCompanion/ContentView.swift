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
    @Environment(\.openSettings) private var openSettings
    @Binding var showAbout: Bool
    @AppStorage(AppLanguage.key) private var language = AppLanguage.system.rawValue

    var body: some View {
        let _ = language // redessine la vue quand la langue change
        return VStack(spacing: 0) {
            // === Toolbar native ===
            ToolbarView(
                language: language,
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
                onOpenSettings: { openSettings() },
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
        // Recharge la messagerie dans la nouvelle langue.
        .onChange(of: language) { _, _ in
            viewModel.goToMessages()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAccountLanguage)) { _ in
            viewModel.openAccountLanguageSettings()
        }
        .onAppear {
            viewModel.initialize()
        }
        .frame(minWidth: 900, minHeight: 620)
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

                Text(tr("J'ai confirmé sur Facebook — Continuer", "I confirmed on Facebook — Continue"))
                    .font(.system(size: 13, weight: .regular, design: .default))
                    .foregroundStyle(.primary)

                Spacer()

                Button(action: { viewModel.confirm2FA() }) {
                    Text(tr("Recharger", "Reload"))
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
                    Button(tr("Recharger", "Reload")) {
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

                    Button(tr("Ouvrir dans Safari", "Open in Safari")) {
                        viewModel.openInSafari()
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
                ProgressView()
                    .controlSize(.large)
                    .scaleEffect(1.2)

                // Texte de statut
                Text(tr("Chargement de Messenger…", "Loading Messenger…"))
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
                Text(tr("Connexion interrompue", "Connection interrupted"))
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
                    Button(tr("Réessayer", "Retry")) {
                        viewModel.loadMessenger()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .font(.system(size: 13, weight: .medium, design: .default))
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

                    Button(tr("Ouvrir dans Safari", "Open in Safari")) {
                        viewModel.openInSafari()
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
