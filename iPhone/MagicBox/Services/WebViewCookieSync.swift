import Foundation
import WebKit

enum WebViewCookieSync {
    static func syncSessionCookies(
        from source: HTTPCookieStorage = .shared,
        to destination: WKHTTPCookieStore,
        for baseURL: URL = APIConfiguration.baseURL,
        cookieName: String = APIConfiguration.sessionCookieName
    ) async {
        guard let cookies = source.cookies(for: baseURL) else {
            return
        }

        for cookie in cookies where cookie.name == cookieName && !cookie.value.isEmpty {
            await destination.setCookie(cookie)
        }
    }
}
