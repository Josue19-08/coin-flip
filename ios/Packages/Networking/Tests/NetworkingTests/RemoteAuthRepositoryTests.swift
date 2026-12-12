import Core
import Foundation
import Testing

@testable import Networking

extension StubbedNetwork {
    @Suite struct RemoteAuthRepositoryTests {
        private let credentials = Credentials(username: "alex.demo", password: "coinflip-demo")

        private func makeRepository(answering answer: StubURLProtocol.Answer) throws -> RemoteAuthRepository {
            StubURLProtocol.requests = []
            StubURLProtocol.answer = answer
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            return RemoteAuthRepository(client: APIClient(baseURL: baseURL, session: StubURLProtocol.session()))
        }

        @Test func signIn_withValidCredentials_returnsTheTokens() async throws {
            let json = #"{"accessToken":"a","refreshToken":"r","expiresIn":900}"#
            let repository = try makeRepository(answering: .success((200, json)))

            let tokens = try await repository.signIn(credentials)

            #expect(tokens == AuthTokens(accessToken: "a", refreshToken: "r", accessTokenLifetime: 900))
        }

        @Test func signIn_withWrongCredentials_throwsInvalidCredentials() async throws {
            let problem = #"{"type":"about:blank","title":"Unauthorized","status":401,"code":"invalid_credentials"}"#
            let repository = try makeRepository(answering: .success((401, problem)))

            await #expect(throws: SignInError.invalidCredentials) {
                try await repository.signIn(credentials)
            }
        }

        @Test func signIn_withoutConnection_throwsAnOfflineFailure() async throws {
            let repository = try makeRepository(answering: .failure(URLError(.notConnectedToInternet)))

            await #expect(throws: SignInError.failed(.offline)) {
                try await repository.signIn(credentials)
            }
        }

        @Test func signIn_whenTheServerFails_throwsAServerFailure() async throws {
            let repository = try makeRepository(answering: .success((503, "{}")))

            await #expect(throws: SignInError.failed(.serverUnavailable)) {
                try await repository.signIn(credentials)
            }
        }
    }
}
