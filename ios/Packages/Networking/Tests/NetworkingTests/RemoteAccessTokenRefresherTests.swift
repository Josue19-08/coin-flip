import Core
import Foundation
import Testing

@testable import Networking

extension StubbedNetwork {
    @Suite struct RemoteAccessTokenRefresherTests {
        private func makeRefresher(answering answer: StubURLProtocol.Answer) throws -> RemoteAccessTokenRefresher {
            StubURLProtocol.requests = []
            StubURLProtocol.answer = answer
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            return RemoteAccessTokenRefresher(
                client: APIClient(baseURL: baseURL, session: StubURLProtocol.session())
            )
        }

        @Test func refresh_returnsTheNewTokens() async throws {
            let json = #"{"accessToken":"access-2","refreshToken":"refresh-2","expiresIn":900}"#
            let refresher = try makeRefresher(answering: .success((200, json)))

            let tokens = try await refresher.refreshTokens(using: "refresh-1")

            #expect(tokens == AuthTokens(accessToken: "access-2", refreshToken: "refresh-2", accessTokenLifetime: 900))
            #expect(StubURLProtocol.requests.last?.url?.path == "/v1/auth/refresh")
            let body = try #require(StubURLProtocol.lastBody)
            #expect(String(bytes: body, encoding: .utf8) == #"{"refreshToken":"refresh-1"}"#)
        }

        @Test func refresh_whenTheServerRejectsTheToken_throwsSessionExpired() async throws {
            let problem = #"{"type":"about:blank","title":"Unauthorized","status":401,"code":"token_expired"}"#
            let refresher = try makeRefresher(answering: .success((401, problem)))

            await #expect(throws: AppError.sessionExpired) {
                try await refresher.refreshTokens(using: "refresh-1")
            }
        }

        @Test func refresh_withoutConnection_throwsOffline() async throws {
            let refresher = try makeRefresher(answering: .failure(URLError(.notConnectedToInternet)))

            await #expect(throws: AppError.offline) {
                try await refresher.refreshTokens(using: "refresh-1")
            }
        }
    }
}
