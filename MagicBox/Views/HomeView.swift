import SwiftUI

struct HomeView: View {
    private let games = [Game.placeholder]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(games) { game in
                        GameCardView(game: game)
                    }
                }
                .padding()
            }
            .navigationTitle("MagicBox")
            .navigationDestination(for: Game.self) { game in
                GamePlaceholderView(game: game)
            }
        }
    }
}

#Preview {
    HomeView()
}
