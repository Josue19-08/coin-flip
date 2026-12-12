import Core
import Foundation
import Testing

@testable import Networking

extension StubbedNetwork {
    @Suite struct APIClientTests {
        private let tokensJSON = #"{"accessToken":"access-1","refreshToken":"refresh-1","expiresIn":900}"#

        private func makeClient() throws -> APIClient {
            StubURLProtocol.requests = []
            StubURLProtocol.lastBody = nil
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            return APIClient(baseURL: baseURL, session: StubURLProtocol.session())
        }

        private func loginError(for answer: StubURLProtocol.Answer) async throws -> NetworkError? {
            let client = try makeClient()
            StubURLProtocol.answer = answer
            do {
                _ = try await client.login(username: "alex.demo", password: "coinflip-demo")
                return nil
            } catch {
                return error as? NetworkError
            }
        }

        // MARK: - Success

        @Test func login_withValidAnswer_returnsDomainTokens() async throws {
            let client = try makeClient()
            StubURLProtocol.answer = .success((200, tokensJSON))

            let tokens = try await client.login(username: "alex.demo", password: "coinflip-demo")

            #expect(tokens == AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900))
        }

        @Test func login_sendsAJsonPostToTheLoginRoute() async throws {
            let client = try makeClient()
            StubURLProtocol.answer = .success((200, tokensJSON))

            _ = try await client.login(username: "alex.demo", password: "coinflip-demo")

            let sent = try #require(StubURLProtocol.requests.first)
            #expect(sent.httpMethod == "POST")
            #expect(sent.url?.path == "/v1/auth/login")
            #expect(sent.value(forHTTPHeaderField: "Content-Type") == "application/json")
            let body = try #require(StubURLProtocol.lastBody)
            let fields = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(fields == ["username": "alex.demo", "password": "coinflip-demo"])
        }

        @Test func everyRequest_carriesItsOwnRequestID() async throws {
            let client = try makeClient()
            StubURLProtocol.answer = .success((200, tokensJSON))

            _ = try await client.login(username: "alex.demo", password: "coinflip-demo")
            _ = try await client.login(username: "alex.demo", password: "coinflip-demo")

            let ids = StubURLProtocol.requests.compactMap { $0.value(forHTTPHeaderField: APIClient.requestIDHeader) }
            #expect(ids.count == 2)
            #expect(ids.allSatisfy { UUID(uuidString: $0) != nil })
            #expect(Set(ids).count == 2)
        }

        // MARK: - Errors

        @Test func login_whenServerRejects_throwsItsErrorCode() async throws {
            let problem = #"{"type":"about:blank","title":"Unauthorized","status":401,"code":"invalid_credentials"}"#

            let error = try await loginError(for: .success((401, problem)))

            #expect(error == .api(status: 401, code: "invalid_credentials"))
        }

        @Test func login_whenServerFailsWithoutProblemBody_usesUnknownCode() async throws {
            let error = try await loginError(for: .success((500, "oops")))

            #expect(error == .api(status: 500, code: "unknown"))
        }

        @Test func login_withoutConnection_throwsOffline() async throws {
            let error = try await loginError(for: .failure(URLError(.notConnectedToInternet)))

            #expect(error == .offline)
        }

        @Test func login_whenServerIsTooSlow_throwsTimedOut() async throws {
            let error = try await loginError(for: .failure(URLError(.timedOut)))

            #expect(error == .timedOut)
        }

        @Test func login_withOtherConnectionFailure_throwsTransport() async throws {
            let error = try await loginError(for: .failure(URLError(.cannotFindHost)))

            #expect(error == .transport)
        }

        @Test func login_withUnexpectedJSON_throwsDecoding() async throws {
            let error = try await loginError(for: .success((200, #"{"hello":"world"}"#)))

            #expect(error == .decoding)
        }
    }
}

@Test(arguments: [
    (NetworkError.offline, AppError.offline),
    (.timedOut, .serverUnavailable),
    (.transport, .serverUnavailable),
    (.api(status: 503, code: "unknown"), .serverUnavailable),
    (.api(status: 401, code: "token_expired"), .sessionExpired),
    (.api(status: 401, code: "invalid_token"), .sessionExpired),
    (.api(status: 401, code: "invalid_credentials"), .unexpected),
    (.api(status: 400, code: "validation_failed"), .unexpected),
    (.decoding, .unexpected),
    (.invalidResponse, .unexpected),
])
func networkError_mapsToTheUserFacingError(error: NetworkError, expected: AppError) {
    #expect(AppError(error) == expected)
}
