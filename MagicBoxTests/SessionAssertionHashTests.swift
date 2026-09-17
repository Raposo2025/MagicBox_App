import CryptoKit
import XCTest
@testable import MagicBox

final class SessionAssertionHashTests: XCTestCase {
    func testClientDataHashUsesSingleUTF8SHA256() {
        let challenge = "4fC0-abc_DEF"
        let challengeData = Data(challenge.utf8)
        let clientDataHash = Data(SHA256.hash(data: challengeData))

        XCTAssertEqual(clientDataHash, ChallengeHashing.sha256UTF8(challenge))
        XCTAssertEqual(clientDataHash.count, 32)
        XCTAssertNotEqual(clientDataHash, Data(SHA256.hash(data: clientDataHash)))
    }
}
