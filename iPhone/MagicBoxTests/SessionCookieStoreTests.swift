import XCTest
@testable import MagicBox

final class SessionCookieStoreTests: XCTestCase {
    func testCookieInfoFindsNamedCookieWithoutLoggingValue() {
        let baseURL = APIConfiguration.baseURL
        let storage = HTTPCookieStorage()
        let expires = Date(timeIntervalSince1970: 1_700_000_000)
        let cookie = HTTPCookie(properties: [
            .name: APIConfiguration.sessionCookieName,
            .value: "secret-token-value",
            .domain: baseURL.host ?? "",
            .path: "/",
            .secure: "TRUE",
            .expires: expires
        ])!
        storage.setCookie(cookie)

        let info = SessionCookieStore.cookieInfo(
            for: baseURL,
            cookieName: APIConfiguration.sessionCookieName,
            cookieStorage: storage
        )

        XCTAssertEqual(info?.name, APIConfiguration.sessionCookieName)
        XCTAssertNotNil(info?.expiresAt)
    }

    func testCookieInfoReturnsNilWhenCookieMissing() {
        let baseURL = URL(string: "https://example.com")!
        let storage = HTTPCookieStorage()

        let info = SessionCookieStore.cookieInfo(
            for: baseURL,
            cookieStorage: storage
        )

        XCTAssertNil(info)
    }
}
