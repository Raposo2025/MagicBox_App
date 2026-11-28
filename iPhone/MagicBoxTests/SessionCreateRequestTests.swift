import XCTest
@testable import MagicBox

final class SessionCreateRequestTests: XCTestCase {
    func testSessionCreateRequestUsesBackendFieldNames() throws {
        let request = SessionCreateRequest(
            challenge: "challenge-value",
            keyId: "key-id-value",
            assertion: "assertion-value"
        )

        let data = try request.encodedJSON()
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])

        XCTAssertEqual(json["challenge"], "challenge-value")
        XCTAssertEqual(json["keyId"], "key-id-value")
        XCTAssertEqual(json["assertion"], "assertion-value")
        XCTAssertNil(json["clientData"])
        XCTAssertNil(json["attestationObject"])
    }
}
