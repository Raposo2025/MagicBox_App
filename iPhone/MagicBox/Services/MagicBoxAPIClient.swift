import Foundation

enum MagicBoxAPIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpStatus(Int, code: String?, message: String?)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid API response"
        case .httpStatus(let status, let code, let message):
            if let code, let message {
                return "HTTP \(status) \(code): \(message)"
            }
            if let message {
                return "HTTP \(status): \(message)"
            }
            return "HTTP \(status)"
        case .decoding(let error):
            return "Failed to decode API response: \(error.localizedDescription)"
        }
    }
}

struct AppAttestChallengeResponse: Decodable {
    let challenge: String
    let expiresIn: Int
}

struct AppAttestRegisterRequest: Encodable {
    let challenge: String
    let keyId: String
    let attestationObject: String
}

struct AppAttestRegisterResponse: Decodable {
    let keyId: String
    let environment: String
    let counter: Int
}

struct SessionChallengeResponse: Decodable {
    let challenge: String
    let expiresIn: Int
}

struct SessionCreateRequest {
    let challenge: String
    let keyId: String
    let assertion: String

    func encodedJSON() throws -> Data {
        let body: [String: String] = [
            "challenge": challenge,
            "keyId": keyId,
            "assertion": assertion
        ]
        return try JSONSerialization.data(withJSONObject: body)
    }
}

struct SessionCreateResponse: Decodable {
    let token: String
    let tokenType: String
    let expiresIn: Int
    let sid: String
    let keyId: String
}

private struct APIErrorBody: Decodable {
    struct Detail: Decodable {
        let code: String
        let message: String
    }

    let error: Detail
}

struct MagicBoxAPIClient {
    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(
        baseURL: URL = APIConfiguration.baseURL,
        session: URLSession = MagicBoxURLSession.shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetchAppAttestChallenge() async throws -> AppAttestChallengeResponse {
        try await perform(
            path: "/api/appattest/challenge",
            httpBody: Data("{}".utf8),
            expectedStatusCodes: [200]
        )
    }

    func registerAppAttest(
        challenge: String,
        keyId: String,
        attestationObject: Data
    ) async throws -> AppAttestRegisterResponse {
        let requestBody = AppAttestRegisterRequest(
            challenge: challenge,
            keyId: keyId,
            attestationObject: attestationObject.base64EncodedString()
        )

        return try await perform(
            path: "/api/appattest/register",
            httpBody: try encoder.encode(requestBody),
            expectedStatusCodes: [201]
        )
    }

    func fetchSessionChallenge() async throws -> SessionChallengeResponse {
        try await performTraced(
            path: "/api/session/challenge",
            httpBody: Data("{}".utf8),
            expectedStatusCodes: [200],
            traceLabel: "SESSION"
        )
    }

    func createSession(
        challenge: String,
        keyId: String,
        assertion: Data
    ) async throws -> SessionCreateResponse {
        let requestBody = SessionCreateRequest(
            challenge: challenge,
            keyId: keyId,
            assertion: assertion.base64EncodedString()
        )

        return try await performTraced(
            path: "/api/session/create",
            httpBody: try requestBody.encodedJSON(),
            expectedStatusCodes: [200],
            traceLabel: "SESSION"
        )
    }

    func bootstrapSession(bearerToken: String) async throws {
        try await performEmpty(
            path: "/api/session/bootstrap",
            httpBody: Data("{}".utf8),
            bearerToken: bearerToken,
            expectedStatusCodes: [204]
        )
    }

    private func performEmpty(
        path: String,
        httpBody: Data,
        bearerToken: String? = nil,
        expectedStatusCodes: Set<Int>
    ) async throws {
        let (data, http) = try await send(
            path: path,
            httpBody: httpBody,
            bearerToken: bearerToken
        )

        if !expectedStatusCodes.contains(http.statusCode) {
            let apiError = try? decoder.decode(APIErrorBody.self, from: data)
            throw MagicBoxAPIError.httpStatus(
                http.statusCode,
                code: apiError?.error.code,
                message: apiError?.error.message
            )
        }
    }

    private func performTraced<Response: Decodable>(
        path: String,
        httpBody: Data,
        bearerToken: String? = nil,
        expectedStatusCodes: Set<Int>,
        traceLabel: String
    ) async throws -> Response {
        let (data, http) = try await send(
            path: path,
            httpBody: httpBody,
            bearerToken: bearerToken
        )

        AppAttestTraceLog.log("\(traceLabel) REQUEST RESPONSE status=\(http.statusCode) path=\(path) body=\(APIResponsePreview.redactedJSON(from: data))")

        if !expectedStatusCodes.contains(http.statusCode) {
            let apiError = try? decoder.decode(APIErrorBody.self, from: data)
            throw MagicBoxAPIError.httpStatus(
                http.statusCode,
                code: apiError?.error.code,
                message: apiError?.error.message
            )
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw MagicBoxAPIError.decoding(error)
        }
    }

    private func perform<Response: Decodable>(
        path: String,
        httpBody: Data,
        bearerToken: String? = nil,
        expectedStatusCodes: Set<Int>
    ) async throws -> Response {
        try await performTraced(
            path: path,
            httpBody: httpBody,
            bearerToken: bearerToken,
            expectedStatusCodes: expectedStatusCodes,
            traceLabel: "API"
        )
    }

    private func send(
        path: String,
        httpBody: Data,
        bearerToken: String? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw MagicBoxAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let bearerToken {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = httpBody

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MagicBoxAPIError.invalidResponse
        }

        return (data, http)
    }
}
