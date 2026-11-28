import Foundation

struct SessionCookieInfo: Equatable {
    let name: String
    let expiresAt: Date?
}

enum SessionCookieStore {
    static func cookieInfo(
        for baseURL: URL,
        cookieName: String = APIConfiguration.sessionCookieName,
        cookieStorage: HTTPCookieStorage = .shared
    ) -> SessionCookieInfo? {
        guard let cookies = cookieStorage.cookies(for: baseURL) else {
            return nil
        }

        guard let cookie = cookies.first(where: { $0.name == cookieName && !$0.value.isEmpty }) else {
            return nil
        }

        return SessionCookieInfo(name: cookie.name, expiresAt: cookie.expiresDate)
    }
}
