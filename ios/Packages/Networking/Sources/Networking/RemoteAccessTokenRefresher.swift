import Core
import Foundation

private struct RefreshRequestDTO: Encodable {
    let refreshToken: String
}

private struct AccessTokenDTO: Decodable, Sendable {
    let accessToken: String
    let expiresIn: TimeInterval
}

/// Exchanges the refresh token for a new access token and reports failures as `AppError`.
public struct RemoteAccessTokenRefresher: AccessTokenRefreshing {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func refreshAccessToken(using refreshToken: String) async throws -> String {
        do {
            let request: Request<AccessTokenDTO> = try .post(
                "auth/refresh",
                body: RefreshRequestDTO(refreshToken: refreshToken)
            )
            return try await client.send(request) { $0.accessToken }
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }
}
