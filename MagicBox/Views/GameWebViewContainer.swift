import SwiftUI

private enum GameLoadState: Equatable {
    case preparing
    case loading
    case ready
    case failed(String)
}

struct GameWebViewContainer: View {
    let game: Game

    @Environment(\.dismiss) private var dismiss
    @Environment(AppAttestService.self) private var appAttestService
    @Environment(SessionService.self) private var sessionService
    @Environment(GameHubMotionService.self) private var motionService
    @State private var loadState: GameLoadState = .preparing

    var body: some View {
        Group {
            switch loadState {
            case .preparing:
                ProgressView("Preparing session…")
            case .loading:
                ProgressView("Loading game…")
            case .ready:
                GameWebView(
                    url: APIConfiguration.gameURL(gameId: game.id),
                    hubGameId: game.hubGameId,
                    motionService: motionService,
                    shouldLoad: true,
                    onError: { message in
                        loadState = .failed(message)
                    }
                )
            case .failed(let message):
                ContentUnavailableView {
                    Label("Game unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Retry") {
                        Task {
                            await prepareGame()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .navigationTitle(game.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close game")
            }
        }
        .background(NavigationSwipeBackDisabler())
        .task {
            await prepareGame()
        }
    }

    @MainActor
    private func prepareGame() async {
        loadState = .preparing

        await appAttestService.ensureRegistered()
        guard appAttestService.isRegistered else {
            loadState = .failed(appAttestFailureMessage())
            return
        }

        await sessionService.ensureAuthenticated()
        guard sessionService.isAuthenticated else {
            loadState = .failed(sessionFailureMessage())
            return
        }

        do {
            try await sessionService.bootstrapWebViewSession()
            loadState = .ready
        } catch {
            loadState = .failed("Game failed to load: \(safeErrorMessage(from: error))")
        }
    }

    private func appAttestFailureMessage() -> String {
        if case .failed(let message) = appAttestService.status {
            return message
        }
        if appAttestService.status == .unsupported {
            return "App Attest is not supported on this device"
        }
        return "App Attest registration is required before opening the game"
    }

    private func sessionFailureMessage() -> String {
        if case .failed(let message) = sessionService.status {
            return message
        }
        return "Session authentication failed"
    }

    private func safeErrorMessage(from error: Error) -> String {
        if let apiError = error as? MagicBoxAPIError {
            return apiError.localizedDescription
        }
        if let sessionError = error as? SessionServiceError {
            return sessionError.localizedDescription ?? "Session error"
        }
        return error.localizedDescription
    }
}

#Preview {
    NavigationStack {
        GameWebViewContainer(game: .placeholder)
            .environment(AppAttestService())
            .environment(SessionService())
            .environment(GameHubMotionService())
    }
}
