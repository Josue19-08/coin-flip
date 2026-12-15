import Core

struct ProfileDTO: Decodable, Sendable {
    let username: String
    let displayName: String
}

/// Reads `GET /auth/me` and reports failures as `AppError`.
public struct RemoteProfileRepository: ProfileRepository {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func profile(accessToken: String) async throws -> UserProfile {
        do {
            let request: Request<ProfileDTO> = Request.get("auth/me").authorized(with: accessToken)
            return try await client.send(request) { UserProfile(displayName: $0.displayName) }
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }
}
