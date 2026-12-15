import Core
import Foundation

/// Where the session tokens live while the app runs and between launches.
public protocol TokenStore: Sendable {
    /// Keeps the tokens: the refresh token on the device, the access token only in memory.
    func save(_ tokens: AuthTokens) async throws
    /// The access token, or `nil` after a relaunch or sign-out.
    func accessToken() async -> String?
    func refreshToken() async throws -> String?
    /// Replaces only the access token (after a refresh); the refresh token stays as it is.
    func replaceAccessToken(_ token: String) async
    /// Forgets both tokens (sign-out).
    func clear() async throws
}

/// The app's `TokenStore`: refresh token in a `SecretStore` (the Keychain), access token in memory.
public actor SessionTokenStore: TokenStore {
    static let refreshTokenKey = "refreshToken"

    private let secrets: any SecretStore
    private var currentAccessToken: String?

    public init(secrets: any SecretStore = KeychainSecretStore()) {
        self.secrets = secrets
    }

    public func save(_ tokens: AuthTokens) throws {
        try secrets.set(Data(tokens.refreshToken.utf8), for: Self.refreshTokenKey)
        currentAccessToken = tokens.accessToken
    }

    public func accessToken() -> String? {
        currentAccessToken
    }

    public func replaceAccessToken(_ token: String) {
        currentAccessToken = token
    }

    public func refreshToken() throws -> String? {
        try secrets.value(for: Self.refreshTokenKey).flatMap { String(data: $0, encoding: .utf8) }
    }

    public func clear() throws {
        currentAccessToken = nil
        try secrets.remove(Self.refreshTokenKey)
    }
}

/// Lets the sign-in use case keep the session without knowing about the Keychain.
extension SessionTokenStore: SessionStore {}
