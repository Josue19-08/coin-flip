import Core

/// Sends requests on behalf of the signed-in user.
///
/// Adds the access token; if the server says it expired, gets a fresh one once and retries once.
/// A second refusal means the session is over (`AppError.sessionExpired` from the caller's mapping).
public struct AuthorizedAPIClient: Sendable {
    private let client: APIClient
    private let tokens: any AccessTokenProviding

    public init(client: APIClient, tokens: any AccessTokenProviding) {
        self.client = client
        self.tokens = tokens
    }

    /// Throws `NetworkError` from the server, or `AppError` from getting a token.
    public func send<DTO, Value: Sendable>(
        _ request: Request<DTO>,
        map: (DTO) -> Value
    ) async throws -> Value {
        let token = try await tokens.validAccessToken()
        do {
            return try await client.send(request.authorized(with: token), map: map)
        } catch let error as NetworkError where error.isExpiredToken {
            let fresh = try await tokens.refreshedAccessToken()
            return try await client.send(request.authorized(with: fresh), map: map)
        }
    }
}

extension NetworkError {
    var isExpiredToken: Bool {
        if case .api(status: 401, _) = self { return true }
        return false
    }
}
