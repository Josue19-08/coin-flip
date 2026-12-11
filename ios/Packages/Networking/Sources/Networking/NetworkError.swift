import Core

/// What can go wrong when talking to the server. Technical: the repository turns it into an `AppError`.
public enum NetworkError: Error, Equatable, Sendable {
    /// The device has no connection.
    case offline
    case timedOut
    /// Any other failure before an answer arrived.
    case transport
    /// The answer was not HTTP.
    case invalidResponse
    /// The server answered with an error. `code` is its stable error code.
    case api(status: Int, code: String)
    /// The answer was not the JSON we expected.
    case decoding
}

extension AppError {
    /// The user-facing failure that matches a network failure.
    public init(_ error: NetworkError) {
        switch error {
        case .offline:
            self = .offline
        case .api(status: 401, code: "token_expired"), .api(status: 401, code: "invalid_token"):
            self = .sessionExpired
        case .api(status: 500..., _), .timedOut, .transport:
            self = .serverUnavailable
        case .invalidResponse, .decoding, .api:
            self = .unexpected
        }
    }
}
