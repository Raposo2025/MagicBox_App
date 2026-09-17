import Foundation

enum APIConfiguration {
    static let baseURL = URL(string: "https://magicbox-api-f6apahayg7e8hegp.centralus-01.azurewebsites.net")!
    static let sessionCookieName = "ihex_session"

    static func gameURL(gameId: String) -> URL {
        baseURL
            .appending(path: "game")
            .appending(component: gameId, directoryHint: .isDirectory)
    }
}
