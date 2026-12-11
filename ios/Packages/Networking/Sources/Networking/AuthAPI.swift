import Core
import Foundation

/// The server's login request and answer, exactly as the JSON looks.
struct LoginRequestDTO: Encodable {
    let username: String
    let password: String
}

struct TokensDTO: Decodable, Sendable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: TimeInterval
}

extension APIClient {
    /// Signs in and returns the tokens. The password is sent once and never kept or logged.
    public func login(username: String, password: String) async throws -> AuthTokens {
        let body = LoginRequestDTO(username: username, password: password)
        let request: Request<TokensDTO> = try .post("auth/login", body: body)
        return try await send(request) { dto in
            AuthTokens(
                accessToken: dto.accessToken,
                refreshToken: dto.refreshToken,
                accessTokenLifetime: dto.expiresIn
            )
        }
    }
}
