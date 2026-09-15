import Foundation

struct Game: Identifiable, Hashable {
    let id: String
    let title: String

    static let placeholder = Game(id: "game-1", title: "Game 1")
}
