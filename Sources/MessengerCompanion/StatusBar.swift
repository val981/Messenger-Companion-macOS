//
//  StatusBar.swift
//  MessengerCompanion
//
//  Barre de statut macOS intégrée.
//  Affiche l'état de chargement et les raccourcis.
//

import SwiftUI

struct StatusBar: View {
    let isLoading: Bool
    let progress: Double
    let canGoBack: Bool
    let canGoForward: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Progress bar (subtle)
            if isLoading {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color(nsColor: .separatorColor))
                            .frame(height: 2)

                        Rectangle()
                            .fill(Color.blue)
                            .frame(width: geometry.size.width * progress, height: 2)
                            .animation(.easeInOut(duration: 0.2), value: progress)
                    }
                }
                .frame(height: 2)
            }

            Spacer()

            // Navigation indicators
            Image(systemName: "arrow.left")
                .font(.system(size: 10))
                .foregroundColor(canGoBack ? .blue : .secondary)

            Image(systemName: "arrow.right")
                .font(.system(size: 10))
                .foregroundColor(canGoForward ? .blue : .secondary)
        }
        .frame(height: 2)
    }
}
