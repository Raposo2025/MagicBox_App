import CryptoKit
import XCTest
@testable import MagicBox

final class ChallengeHashingTests: XCTestCase {
    func testSha256UTF8MatchesCryptoKit() {
        let challenge = "abc123_challenge-value"
        let expected = Data(SHA256.hash(data: Data(challenge.utf8)))

        XCTAssertEqual(ChallengeHashing.sha256UTF8(challenge), expected)
    }

    func testSha256UTF8UsesExactUTF8Bytes() {
        let challenge = "4fC0-abc_DEF"
        let expected = Data(SHA256.hash(data: Data(challenge.utf8)))

        XCTAssertEqual(ChallengeHashing.sha256UTF8(challenge), expected)
        XCTAssertEqual(ChallengeHashing.sha256UTF8(challenge).count, 32)
    }
}
