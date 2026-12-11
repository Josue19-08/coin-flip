import Foundation

/// The result of signing in. Printing it never shows the tokens.
public struct AuthTokens: Equatable, Sendable, CustomStringConvertible {
    public let accessToken: String
    public let refreshToken: String
    /// Seconds the access token stays valid.
    public let accessTokenLifetime: TimeInterval

    public init(accessToken: String, refreshToken: String, accessTokenLifetime: TimeInterval) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.accessTokenLifetime = accessTokenLifetime
    }

    public var description: String { "AuthTokens(redacted)" }
}
