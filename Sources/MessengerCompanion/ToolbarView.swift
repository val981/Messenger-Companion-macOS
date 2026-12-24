//
//  ToolbarView.swift
//  MessengerCompanion
//
//  Barre d'outils native macOS avec boutons de navigation,
//  identité de l'application et accès aux paramètres.
//  Design Aqua-inspired moderne.
//

import SwiftUI

struct ToolbarView: View {
    let language: String // redessine la barre quand la langue change
    let canGoBack: Bool
    let canGoForward: Bool
    let isLoading: Bool
    let isMessengerLoaded: Bool
    let currentURL: String
    let showConfirm2FAButton: Bool

    let onGoBack: () -> Void
    let onGoForward: () -> Void
    let onRefresh: () -> Void
    let onOpenInSafari: () -> Void
    let onOpenSettings: () -> Void
    let onConfirm2FA: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // === Gauche : Navigation ===
            HStack(spacing: 1) {
                navButton(
                    systemImage: "chevron.left",
                    isActive: canGoBack,
                    action: onGoBack,
                    shortcutKey: "["
                )

                navButton(
                    systemImage: "chevron.right",
                    isActive: canGoForward,
                    action: onGoForward,
                    shortcutKey: "]"
                )

                navButton(
                    systemImage: "arrow.clockwise",
                    isActive: true,
                    action: onRefresh,
                    shortcutKey: "r"
                )
            }
            .padding(.leading, 2)

            Spacer()

            // === Centre : Identité Messenger ===
            HStack(spacing: 8) {
                // Icone Messenger
                Image(systemName: "message.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue, Color.blue.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Text("Messenger Companion")
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundStyle(.primary)
            }

            Spacer()

            // === Droite : Status + Actions ===
            HStack(spacing: 1) {
                // Indicateur de statut
                statusIndicator

                Divider()
                    .frame(height: 18)

                // Bouton Safari
                actionButton(
                    systemImage: "safari",
                    action: onOpenInSafari,
                    tooltip: tr("Ouvrir dans Safari", "Open in Safari")
                )

                Divider()
                    .frame(height: 18)

                // Bouton Paramètres
                actionButton(
                    systemImage: "gearshape",
                    action: onOpenSettings,
                    tooltip: tr("Paramètres", "Settings")
                )

                // Bouton de confirmation 2FA (visible uniquement quand nécessaire)
                if showConfirm2FAButton {
                    confirm2FABtn
                }
            }
        }
        .frame(height: 40)
        .padding(.horizontal, 12)
        .background(
            Color(nsColor: .textBackgroundColor)
        )
        .overlay(
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }

    // MARK: - Status indicator

    @ViewBuilder
    private var statusIndicator: some View {
        if isLoading {
            ProgressView()
                .progressViewStyle(.circular)
                .controlSize(.small)
                .foregroundStyle(.secondary)
                .help(tr("Chargement en cours…", "Loading…"))
        } else if isMessengerLoaded {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 10))
                .foregroundStyle(.green)
                .help(tr("Connexion sécurisée", "Secure connection"))
        } else {
            Image(systemName: "circle.dashed")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .help(tr("En attente de connexion", "Waiting for connection"))
        }
    }

    // MARK: - Navigation button (with keyboard shortcut hint)

    private func navButton(
        systemImage: String,
        isActive: Bool,
        action: @escaping () -> Void,
        shortcutKey: String
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .regular))
        }
        .buttonStyle(.plain)
        .foregroundStyle(isActive ? Color(nsColor: .labelColor) : Color(nsColor: .secondaryLabelColor).opacity(0.5))
        .frame(width: 30, height: 28)
        .background(
            isActive
                ? Color(nsColor: .controlBackgroundColor).opacity(0.45).cornerRadius(6)
                : Color.clear.cornerRadius(6)
        )
        .help("Cmd + \(shortcutKey.uppercased())")
        .disabled(!isActive)
    }

    // MARK: - Action button (small, no background)

    private func actionButton(
        systemImage: String,
        action: @escaping () -> Void,
        tooltip: String
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .frame(width: 28, height: 28)
        .background(
            Color(nsColor: .controlBackgroundColor)
                .opacity(0.35)
                .cornerRadius(5)
        )
        .help(tooltip)
    }

    // MARK: - 2FA confirmation button (prominent, always visible when shown)

    private var confirm2FABtn: some View {
        Button(action: onConfirm2FA) {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.badge.shield.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)

                Text(tr("Continuer", "Continue"))
                    .font(.system(size: 12, weight: .medium, design: .default))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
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
        .help(tr("J'ai confirmé la connexion sur Facebook — Recharger Messenger", "I confirmed the login on Facebook — Reload Messenger"))
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: 0) {
        ToolbarView(
            language: "system",
            canGoBack: true,
            canGoForward: false,
            isLoading: false,
            isMessengerLoaded: true,
            currentURL: "https://www.messenger.com/",
            showConfirm2FAButton: false,
            onGoBack: {},
            onGoForward: {},
            onRefresh: {},
            onOpenInSafari: {},
            onOpenSettings: {},
            onConfirm2FA: {}
        )

        Rectangle()
            .fill(Color(nsColor: .windowBackgroundColor))
            .frame(height: 150)
    }
}
#endif
