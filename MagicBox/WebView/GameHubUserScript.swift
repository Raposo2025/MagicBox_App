import WebKit

enum GameHubUserScript {
    static func make(gameId: String) -> WKUserScript {
        let source = """
        window.__GAME_HUB__ = { gameId: "\(gameId)", motion: "native" };
        document.documentElement.classList.add("shell-hub");
        """
        return WKUserScript(
            source: source,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
    }
}
