import Core
import Foundation
import Testing

@testable import Networking

private actor Tokens: AccessTokenProviding {
    func validAccessToken() async throws -> String { "access-1" }
    func refreshedAccessToken() async throws -> String { "access-2" }
}

extension StubbedNetwork {
    @Suite struct RemoteCardsRepositoryTests {
        private func client(_ answers: [StubURLProtocol.Answer]) throws -> APIClient {
            StubURLProtocol.requests = []
            StubURLProtocol.lastBody = nil
            StubURLProtocol.queued = answers
            StubURLProtocol.answer = .success((500, "{}"))
            return APIClient(
                baseURL: try #require(URL(string: "https://example.test/v1")), session: StubURLProtocol.session())
        }

        @Test func cards_keepOnlyTheLastFourDigits() async throws {
            let json = #"{"items":[{"id":"c1","accountId":"a1","last4":"1234","blocked":false}]}"#
            let repository = RemoteCardsRepository(
                api: AuthorizedAPIClient(client: try client([.success((200, json))]), tokens: Tokens()))

            let cards = try await repository.cards()

            #expect(cards == [Card(id: "c1", accountID: "a1", last4: "1234", blocked: false)])
            #expect(cards[0].masked == "•••• 1234")
            #expect(!String(describing: cards[0]).contains("0000"))
        }

        @Test func block_callsTheCardsRoute() async throws {
            let json = #"{"id":"c1","accountId":"a1","last4":"1234","blocked":true}"#
            let repository = RemoteCardsRepository(
                api: AuthorizedAPIClient(client: try client([.success((200, json))]), tokens: Tokens()))

            let card = try await repository.setBlocked(true, cardID: "c1")

            #expect(card.blocked)
            #expect(StubURLProtocol.requests.first?.url?.path == "/v1/cards/c1/block")
        }

        @Test func publicBlock_sendsNoTokenAndAcceptsTheNeutralAnswer() async throws {
            let blocker = RemotePublicCardBlocker(client: try client([.success((202, #"{"status":"received"}"#))]))

            try await blocker.blockCard(username: "alex.demo", last4: "1234")

            let request = try #require(StubURLProtocol.requests.first)
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
            #expect(request.url?.path == "/v1/cards/block")
        }

        @Test func publicBlock_tooManyTries() async throws {
            let blocker = RemotePublicCardBlocker(
                client: try client([.success((429, #"{"code":"too_many_requests"}"#))]))

            await #expect(throws: PublicBlockError.tooManyAttempts) {
                try await blocker.blockCard(username: "alex.demo", last4: "1234")
            }
        }
    }
}
