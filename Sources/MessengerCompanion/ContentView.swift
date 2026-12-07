//
//  ContentView.swift
//  MessengerCompanion
//
//  Vue principale de l'application.
//  Combine la barre d'outils native et le composant WebKit.
//

import SwiftUI

struct ContentView: View {
    let viewModel: AppState
    @State private var showSettings = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // URL Bar - native macOS style
                URLBarView(
                    currentURL: viewModel.currentURL?.absoluteString ?? "https://www.messenger.com/",
                    isMessengerLoaded: viewModel.isMessengerLoaded
                )
                .padding(.horizontal)
                .padding(.bottom, 4)

                Divider()

                // Main content area
                if viewModel.isMessengerLoaded {
                    WebViewContainer(viewModel: viewModel)
                } else if let error = viewModel.errorMessage {
                    ErrorView(message: error) {
                        viewModel.loadMessenger()
                    }
                } else {
                    // Loading / initial state
                    InitialLoadingView()
                }
            }
        }
        .onAppear {
            viewModel.initialize()
        }
    }
}

// MARK: - URL Bar

struct URLBarView: View {
    let currentURL: String
    let isMessengerLoaded: Bool

    var body: some View {
        HStack(spacing: 8) {
            // Connection indicator
            Image(systemName: isMessengerLoaded ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundColor(isMessengerLoaded ? .green : .orange)
                .font(.system(size: 12))

            // URL text
            Text(currentURL)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            // Refresh button
            Button(action: {}) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
        }
        .padding(6)
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - Initial Loading View

struct InitialLoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "message.fill")
                .font(.system(size: 48))
                .foregroundColor(.blue)

            Text("Messenger")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Chargement de messenger.com…")
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Error View

struct ErrorView: View {
    let message: String
    let retryAction: () -> Void

    var body: some View {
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
                .padding(.horizontal)

            HStack(spacing: 12) {
                Button("Réessayer") {
                    retryAction()
                }
                .buttonStyle(.bordered)
                .tint(.blue)

                Button("Ouvrir dans Safari") {
                    NSWorkspace.shared.open(URL(string: "https://www.messenger.com/")!)
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ContentView(viewModel: AppState())
}
#endif
