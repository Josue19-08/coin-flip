/// Exchanges the refresh token for new tokens. Implemented by `Networking`.
///
/// The server rotates the refresh token: the one sent stops working and a new one comes back.
public protocol AccessTokenRefreshing: Sendable {
    /// Throws only `AppError` (`.sessionExpired` when the refresh token is no longer accepted)
    /// or `CancellationError`.
    func refreshTokens(using refreshToken: String) async throws -> AuthTokens
}

/// Gives the access token for an API call. Implemented by `AppSecurity`.
public protocol AccessTokenProviding: Sendable {
    /// The current token, or a fresh one if none is in memory. Throws `AppError`.
    func validAccessToken() async throws -> String
    /// A new token, for when the server said the current one expired. Throws `AppError`.
    func refreshedAccessToken() async throws -> String
}
