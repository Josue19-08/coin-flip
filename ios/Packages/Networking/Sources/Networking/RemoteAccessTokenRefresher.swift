import Core
import Foundation

private struct RefreshRequestDTO: Encodable {
    let refreshToken: String
}

/// Exchanges the refresh token for new tokens and reports failures as `AppError`.
public struct RemoteAccessTokenRefresher: AccessTokenRefreshing {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func refreshTokens(using refreshToken: String) async throws -> AuthTokens {
        do {
            let request: Request<TokensDTO> = try .post(
                "auth/refresh",
                body: RefreshRequestDTO(refreshToken: refreshToken)
            )
            return try await client.send(request) { dto in
                AuthTokens(
                    accessToken: dto.accessToken,
                    refreshToken: dto.refreshToken,
                    accessTokenLifetime: dto.expiresIn
                )
            }
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }
}
