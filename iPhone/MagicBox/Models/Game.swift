import Foundation

struct Game: Identifiable, Hashable {
    let id: String
    let title: String
    let hubGameId: String

    static let placeholder = Game(id: "iHex", title: "iHex", hubGameId: "ihex")
}
