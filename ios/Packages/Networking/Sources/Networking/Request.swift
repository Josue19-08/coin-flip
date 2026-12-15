import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
}

/// What to ask the server, and the shape (`DTO`) of the answer.
public struct Request<DTO: Decodable & Sendable>: Sendable {
    let method: HTTPMethod
    let path: String
    let body: Data?
    /// Sent as `Authorization: Bearer …`. Never logged.
    private(set) var accessToken: String?

    public static func get(_ path: String) -> Request {
        Request(method: .get, path: path, body: nil)
    }

    public static func post(_ path: String, body: some Encodable) throws -> Request {
        Request(method: .post, path: path, body: try JSONEncoder().encode(body))
    }

    /// The same request, sent on behalf of the signed-in user.
    public func authorized(with accessToken: String) -> Request {
        var copy = self
        copy.accessToken = accessToken
        return copy
    }
}
