import XCTest
@testable import MagicBox

final class GameURLTests: XCTestCase {
    func testGameURLUsesProtectedRoute() {
        let url = APIConfiguration.gameURL(gameId: "iHex")
        XCTAssertEqual(
            url.absoluteString,
            "https://magicbox-api-f6apahayg7e8hegp.centralus-01.azurewebsites.net/game/iHex/"
        )
    }
}
