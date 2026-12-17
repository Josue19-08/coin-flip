/// Asks the server to sign the user in. Implemented by `Networking`.
public protocol AuthRepository: Sendable {
    func signIn(_ credentials: Credentials) async throws -> AuthTokens
}

/// Where a signed-in session is kept. Implemented by `AppSecurity`.
public protocol SessionStore: Sendable {
    /// Keeps the tokens of a password sign-in. `username` tells whether it is the account this
    /// device already remembers (ADR-013).
    func startSession(_ tokens: AuthTokens, username: String) async throws
    func clear() async throws
}

/// Signs the user in and keeps the session. The password is used once and never stored.
public struct SignInUseCase: Sendable {
    private let auth: any AuthRepository
    private let session: any SessionStore

    public init(auth: any AuthRepository, session: any SessionStore) {
        self.auth = auth
        self.session = session
    }

    /// Throws only `SignInError` (or `CancellationError` when the task is cancelled).
    public func execute(_ credentials: Credentials) async throws {
        do {
            let tokens = try await auth.signIn(credentials)
            try await session.startSession(tokens, username: credentials.username)
        } catch let error as SignInError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw SignInError.failed(.unexpected)
        }
    }
}
