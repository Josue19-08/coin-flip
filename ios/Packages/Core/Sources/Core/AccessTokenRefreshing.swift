/// Asks the server for a new access token. Implemented by `Networking`.
public protocol AccessTokenRefreshing: Sendable {
    /// Throws only `AppError` (`.sessionExpired` when the refresh token is no longer accepted)
    /// or `CancellationError`.
    func refreshAccessToken(using refreshToken: String) async throws -> String
}
