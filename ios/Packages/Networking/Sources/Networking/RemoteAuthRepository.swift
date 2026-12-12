import Core

/// Signs in against the server and reports failures as `SignInError`.
public struct RemoteAuthRepository: AuthRepository {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func signIn(_ credentials: Credentials) async throws -> AuthTokens {
        do {
            return try await client.login(username: credentials.username, password: credentials.password)
        } catch let error as NetworkError {
            throw SignInError(error)
        }
    }
}

extension SignInError {
    /// Wrong credentials get their own case; every other failure is the matching `AppError`.
    public init(_ error: NetworkError) {
        if case .api(status: 401, code: "invalid_credentials") = error {
            self = .invalidCredentials
        } else {
            self = .failed(AppError(error))
        }
    }
}
