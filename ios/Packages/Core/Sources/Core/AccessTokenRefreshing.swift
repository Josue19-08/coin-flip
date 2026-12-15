/// Exchanges the refresh token for new tokens. Implemented by `Networking`.
///
/// The server rotates the refresh token: the one sent stops working and a new one comes back.
public protocol AccessTokenRefreshing: Sendable {
    /// Throws only `AppError` (`.sessionExpired` when the refresh token is no longer accepted)
    /// or `CancellationError`.
    func refreshTokens(using refreshToken: String) async throws -> AuthTokens
}
