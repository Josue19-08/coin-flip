import Foundation
import os

/// Sends requests and turns answers into domain values or a `NetworkError`.
public struct APIClient: Sendable {
    public static let requestIDHeader = "X-Request-Id"

    private let baseURL: URL
    private let session: URLSession
    private let makeRequestID: @Sendable () -> String
    private let logger = Logger(subsystem: "app.coinflip", category: "Networking")

    /// `session` is a parameter so tests can pass one that talks to a fake server.
    public init(
        baseURL: URL,
        session: URLSession = .shared,
        makeRequestID: @escaping @Sendable () -> String = { UUID().uuidString }
    ) {
        self.baseURL = baseURL
        self.session = session
        self.makeRequestID = makeRequestID
    }

    /// Sends `request`, decodes the answer as a `DTO` and maps it to the domain type.
    public func send<DTO, Value: Sendable>(
        _ request: Request<DTO>,
        map: (DTO) -> Value
    ) async throws -> Value {
        let requestID = makeRequestID()
        let (data, response) = try await perform(urlRequest(for: request, requestID: requestID))
        logger.debug(
            """
            \(request.method.rawValue, privacy: .public) \(request.path, privacy: .public) \
            -> \(response.statusCode, privacy: .public) [\(requestID, privacy: .public)]
            """
        )

        guard (200..<300).contains(response.statusCode) else {
            throw NetworkError.api(status: response.statusCode, code: Self.errorCode(in: data))
        }
        if data.isEmpty, let empty = EmptyResponse() as? DTO {
            return map(empty)
        }
        do {
            return map(try JSONDecoder().decode(DTO.self, from: data))
        } catch {
            throw NetworkError.decoding
        }
    }

    private func urlRequest(for request: Request<some Any>, requestID: String) -> URLRequest {
        var url = baseURL.appendingPathComponent(request.path)
        if !request.query.isEmpty { url.append(queryItems: request.query) }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.setValue(requestID, forHTTPHeaderField: Self.requestIDHeader)
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        if let accessToken = request.accessToken {
            urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if let body = request.body {
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            urlRequest.httpBody = body
        }
        return urlRequest
    }

    private func perform(_ urlRequest: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
            return (data, http)
        } catch let error as URLError {
            throw Self.networkError(for: error)
        }
    }

    private static func networkError(for error: URLError) -> Error {
        switch error.code {
        case .cancelled: CancellationError()
        case .notConnectedToInternet, .networkConnectionLost: NetworkError.offline
        case .timedOut: NetworkError.timedOut
        default: NetworkError.transport
        }
    }

    /// The server's stable `code` (RFC 9457 problem), or "unknown" when the body has none.
    private static func errorCode(in data: Data) -> String {
        struct Problem: Decodable { let code: String }
        return (try? JSONDecoder().decode(Problem.self, from: data))?.code ?? "unknown"
    }
}
