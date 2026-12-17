import Foundation
import Testing

/// Every test that uses `StubURLProtocol` goes inside this suite: they share one fake server,
/// so they must run one after another.
@Suite(.serialized) enum StubbedNetwork {}

/// A fake server: answers every request from memory, so tests never touch the network.
final class StubURLProtocol: URLProtocol {
    typealias Answer = Result<(status: Int, body: String), URLError>

    nonisolated(unsafe) static var answer: Answer = .success((200, "{}"))
    /// Answers used one per request, before falling back to `answer`.
    nonisolated(unsafe) static var queued: [Answer] = []
    nonisolated(unsafe) static var requests: [URLRequest] = []
    nonisolated(unsafe) static var lastBody: Data?

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.requests.append(request)
        Self.lastBody = request.httpBodyStream.map(Self.read)

        let answer = Self.queued.isEmpty ? Self.answer : Self.queued.removeFirst()
        switch answer {
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case .success(let reply):
            let url = request.url ?? URL(fileURLWithPath: "/")
            if let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: nil, headerFields: nil) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    /// A request body reaches a `URLProtocol` as a stream; this reads it all.
    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
