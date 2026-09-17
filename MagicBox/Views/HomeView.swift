import SwiftUI

struct HomeView: View {
    @State private var activeGame: Game?

    private let games = [Game.placeholder]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(games) { game in
                        GameCardView(game: game) {
                            activeGame = game
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("MagicBox")
        }
        .fullScreenCover(item: $activeGame) { game in
            NavigationStack {
                GameWebViewContainer(game: game)
            }
            .interactiveDismissDisabled()
        }
    }
}

#Preview {
    HomeView()
        .environment(AppAttestService())
        .environment(SessionService())
}
