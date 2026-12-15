import Core
import Foundation
import Testing

@testable import Networking

extension StubbedNetwork {
    @Suite struct RemoteProfileRepositoryTests {
        private func makeRepository(answering answer: StubURLProtocol.Answer) throws -> RemoteProfileRepository {
            StubURLProtocol.requests = []
            StubURLProtocol.answer = answer
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            return RemoteProfileRepository(client: APIClient(baseURL: baseURL, session: StubURLProtocol.session()))
        }

        @Test func profile_sendsTheTokenAndReturnsTheName() async throws {
            let repository = try makeRepository(
                answering: .success((200, #"{"username":"alex.demo","displayName":"Alex Demo"}"#)))

            let profile = try await repository.profile(accessToken: "access-1")

            #expect(profile == UserProfile(displayName: "Alex Demo"))
            let request = try #require(StubURLProtocol.requests.first)
            #expect(request.url?.path == "/v1/auth/me")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
        }

        @Test func profile_withAnExpiredToken_isASessionError() async throws {
            let problem = #"{"type":"about:blank","title":"Unauthorized","status":401,"code":"token_expired"}"#
            let repository = try makeRepository(answering: .success((401, problem)))

            await #expect(throws: AppError.self) { try await repository.profile(accessToken: "old") }
        }
    }
}
