//
//  ToolbarView.swift
//  MessengerCompanion
//
//  Barre d'outils native macOS avec boutons de navigation,
//  identité de l'application et accès aux paramètres.
//

import SwiftUI

struct ToolbarView: View {
    let canGoBack: Bool
    let canGoForward: Bool
    let isLoading: Bool
    let isMessengerLoaded: Bool
    let currentURL: String

    let onGoBack: () -> Void
    let onGoForward: () -> Void
    let onRefresh: () -> Void
    let onOpenInSafari: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // === Gauche : Navigation ===
            HStack(spacing: 2) {
                navigationButton(
                    systemImage: "chevron.left",
                    label: "Retour",
                    isEnabled: canGoBack,
                    action: onGoBack
                )

                navigationButton(
                    systemImage: "chevron.right",
                    label: "Avant",
                    isEnabled: canGoForward,
                    action: onGoForward
                )

                navigationButton(
                    systemImage: "arrow.clockwise",
                    label: "Actualiser",
                    isEnabled: !isLoading,
                    action: onRefresh
                )
                .disabled(isLoading)
            }

            Spacer()

            // === Centre : Identité ===
            HStack(spacing: 6) {
                Image(systemName: "message.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.blue)

                Text("Messenger Companion")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
            }

            Spacer()

            // === Droite : Actions ===
            HStack(spacing: 2) {
                // Indicateur de connexion
                Image(systemName: isMessengerLoaded ? "lock.shield" : "circle.dashed")
                    .font(.system(size: 11))
                    .foregroundColor(isMessengerLoaded ? .green : .orange)
                    .help(isMessengerLoaded ? "Connexion sécurisée" : "En attente de connexion")

                Divider()
                    .frame(height: 16)

                Button(action: onOpenInSafari) {
                    Image(systemName: "safari")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .help("Ouvrir dans Safari")

                Divider()
                    .frame(height: 16)

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .help("Paramètres")
            }
        }
        .frame(height: 38)
        .padding(.horizontal, 10)
        .background(Color(nsColor: .textBackgroundColor))
        .animation(.easeInOut(duration: 0.15), value: isLoading)
    }

    // MARK: - Navigation button

    private func navigationButton(
        systemImage: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12))
        }
        .buttonStyle(.plain)
        .foregroundColor(isEnabled ? Color(nsColor: .labelColor) : Color(nsColor: .secondaryLabelColor))
        .frame(width: 28, height: 28)
        .background(isEnabled ? Color(nsColor: .controlBackgroundColor).opacity(0.5) : Color.clear)
        .cornerRadius(5)
        .help(label)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: 0) {
        ToolbarView(
            canGoBack: true,
            canGoForward: false,
            isLoading: false,
            isMessengerLoaded: true,
            currentURL: "https://www.messenger.com/",
            onGoBack: {},
            onGoForward: {},
            onRefresh: {},
            onOpenInSafari: {},
            onOpenSettings: {}
        )

        Rectangle()
            .fill(Color(nsColor: .windowBackgroundColor))
            .frame(height: 200)
    }
}
#endif