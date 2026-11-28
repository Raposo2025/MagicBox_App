import SwiftUI

struct GamePlaceholderView: View {
    let game: Game

    var body: some View {
        ContentUnavailableView(
            game.title,
            systemImage: "gamecontroller",
            description: Text("This game will open here.")
        )
        .navigationTitle(game.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        GamePlaceholderView(game: .placeholder)
    }
}
