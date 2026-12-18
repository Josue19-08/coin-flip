import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case delete = "DELETE"
}

/// The answer of a request that returns no body (204).
public struct EmptyResponse: Decodable, Sendable {
    public init() {}
}

/// What to ask the server, and the shape (`DTO`) of the answer.
public struct Request<DTO: Decodable & Sendable>: Sendable {
    let method: HTTPMethod
    let path: String
    let body: Data?
    /// Sent as the URL's query string, e.g. `?cursor=…&limit=20`.
    private(set) var query: [URLQueryItem] = []
    /// Sent as `Authorization: Bearer …`. Never logged.
    private(set) var accessToken: String?
    /// Extra headers, such as `Idempotency-Key`.
    private(set) var headers: [String: String] = [:]

    public static func get(_ path: String) -> Request {
        Request(method: .get, path: path, body: nil)
    }

    public static func delete(_ path: String) -> Request {
        Request(method: .delete, path: path, body: nil)
    }

    /// The same request with one more header.
    public func header(_ name: String, _ value: String) -> Request {
        var copy = self
        copy.headers[name] = value
        return copy
    }

    public static func post(_ path: String, body: some Encodable) throws -> Request {
        Request(method: .post, path: path, body: try JSONEncoder().encode(body))
    }

    /// The same request with query parameters; `nil` values are left out.
    public func query(_ items: [String: String?]) -> Request {
        var copy = self
        copy.query = items.compactMap { name, value in value.map { URLQueryItem(name: name, value: $0) } }
            .sorted { $0.name < $1.name }
        return copy
    }

    /// The same request, sent on behalf of the signed-in user.
    public func authorized(with accessToken: String) -> Request {
        var copy = self
        copy.accessToken = accessToken
        return copy
    }
}
