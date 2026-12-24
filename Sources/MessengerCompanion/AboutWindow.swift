//
//  AboutWindow.swift
//  MessengerCompanion
//
//  Fenêtre « À propos » personnalisée avec l'identité visuelle Aqua modernisé.
//

import SwiftUI

struct AboutWindow: View {
    @Environment(\.dismiss) private var dismiss
    private let appName: String = "Messenger Companion"
    private let appVersion: String = {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            ?? "2.5.0"
    }()
    private var appDescription: String { tr("Vos conversations Messenger dans une application native pour macOS.", "Your Messenger conversations in a native macOS app.") }
    private var disclaimer: String { tr("Application indépendante, non affiliée à Meta Platforms, Inc.", "Independent app, not affiliated with Meta Platforms, Inc.") }
    private let copyright = "Copyright 2026 Messenger Companion"

    private var iconImage: NSImage? {
        NSApp.applicationIconImage
    }

    var body: some View {
        VStack(spacing: 16) {
            // Icône
            if let nsImage = iconImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
            }

            // Nom et version
            Text(appName)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)

            Text("Version \(appVersion)")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Description
            Text(appDescription)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 4)

            // Ligne séparatrice subtile
            Rectangle()
                .fill(LinearGradient(
                    colors: [.clear, .secondary.opacity(0.3)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(height: 1)
                .padding(.vertical, 8)

            // Disclaimer
            Text(disclaimer)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 4)

            // Copyright
            Text(copyright)
                .font(.caption2)
                .foregroundStyle(.secondary.opacity(0.7))

            Button(tr("Fermer", "Close")) { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(28)
        .frame(width: 340)
    }
}

// MARK: - Preview

#if DEBUG
struct AboutWindow_Previews: PreviewProvider {
    static var previews: some View {
        AboutWindow()
    }
}
#endif
