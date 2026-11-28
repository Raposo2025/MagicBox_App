import Foundation

enum APIConfiguration {
    static let baseURL = URL(string: "https://magicbox-api-f6apahayg7e8hegp.centralus-01.azurewebsites.net")!
    static let sessionCookieName = "ihex_session"
    static let useDevelopmentGame = true
    static let iHexDevelopmentURL = URL(string: "https://icy-island-0ab706010.3.azurestaticapps.net")!

    private struct PublicConfigResponse: Decodable {
        struct Games: Decodable {
            let iHex: String
        }

        let games: Games
    }

    static func gameURL(gameId: String) -> URL {
        baseURL
            .appending(path: "game")
            .appending(component: gameId, directoryHint: .isDirectory)
    }

    static func resolvedGameURL(gameId: String) async -> URL {
        let fallbackURL = gameURL(gameId: gameId)

        if useDevelopmentGame,
           gameId.caseInsensitiveCompare("iHex") == .orderedSame {
            return iHexDevelopmentURL
        }

        guard gameId.caseInsensitiveCompare("iHex") == .orderedSame,
              let configURL = URL(string: "/api/config", relativeTo: baseURL)?.absoluteURL else {
            return fallbackURL
        }

        do {
            var request = URLRequest(url: configURL)
            request.httpMethod = "GET"
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.cachePolicy = .reloadIgnoringLocalCacheData

            let (data, response) = try await MagicBoxURLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                return fallbackURL
            }

            let config = try JSONDecoder().decode(PublicConfigResponse.self, from: data)
            guard let remoteURL = URL(string: config.games.iHex),
                  let scheme = remoteURL.scheme?.lowercased(),
                  scheme == "https" else {
                return fallbackURL
            }

            return remoteURL
        } catch {
            return fallbackURL
        }
    }
}
