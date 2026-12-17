import Core
import Foundation
import Testing

@testable import Networking

/// Hands out tokens and counts refreshes.
private actor FakeTokens: AccessTokenProviding {
    private(set) var refreshes = 0
    private let refreshFails: Bool

    init(refreshFails: Bool = false) {
        self.refreshFails = refreshFails
    }

    func validAccessToken() async throws -> String { "access-1" }

    func refreshedAccessToken() async throws -> String {
        refreshes += 1
        if refreshFails { throw AppError.sessionExpired }
        return "access-2"
    }
}

extension StubbedNetwork {
    @Suite struct RemoteAccountsRepositoryTests {
        private let expired = #"{"type":"about:blank","title":"Unauthorized","status":401,"code":"token_expired"}"#
        private let accountsJSON =
            #"{"items":[{"id":"acc-1","name":"Everyday","number":"CF01","balance":"1250.40","currency":"USD"}]}"#

        private func makeRepository(
            _ answers: [StubURLProtocol.Answer],
            tokens: FakeTokens = FakeTokens()
        ) throws -> RemoteAccountsRepository {
            StubURLProtocol.requests = []
            StubURLProtocol.queued = answers
            StubURLProtocol.answer = .success((500, "{}"))
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            let client = APIClient(baseURL: baseURL, session: StubURLProtocol.session())
            return RemoteAccountsRepository(api: AuthorizedAPIClient(client: client, tokens: tokens))
        }

        @Test func accounts_decodeMoneyAsDecimalAndSendTheToken() async throws {
            let repository = try makeRepository([.success((200, accountsJSON))])

            let accounts = try await repository.accounts()

            let expected = Account(
                id: "acc-1", name: "Everyday", number: "CF01", balance: Decimal(string: "1250.40") ?? 0, currency: "USD"
            )
            #expect(accounts == [expected])
            #expect(StubURLProtocol.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
        }

        @Test func anExpiredToken_isRefreshedOnceAndTheRequestRetried() async throws {
            let tokens = FakeTokens()
            let repository = try makeRepository(
                [.success((401, expired)), .success((200, accountsJSON))], tokens: tokens)

            let accounts = try await repository.accounts()

            #expect(accounts.count == 1)
            #expect(await tokens.refreshes == 1)
            #expect(
                StubURLProtocol.requests.map { $0.value(forHTTPHeaderField: "Authorization") } == [
                    "Bearer access-1", "Bearer access-2",
                ])
        }

        @Test func aSecondRefusal_endsTheSession() async throws {
            let repository = try makeRepository([.success((401, expired)), .success((401, expired))])

            await #expect(throws: AppError.sessionExpired) { try await repository.accounts() }
        }

        @Test func aRefreshThatFails_endsTheSession() async throws {
            let repository = try makeRepository([.success((401, expired))], tokens: FakeTokens(refreshFails: true))

            await #expect(throws: AppError.sessionExpired) { try await repository.accounts() }
        }

        @Test func transactions_sendCursorAndFiltersAndDecodeThePage() async throws {
            let json = #"""
                {"items":[{"id":"t1","type":"debit","amount":"4.50","currency":"USD","description":"Coffee",
                "occurredAt":"2026-01-31T12:00:00.000Z"}],"nextCursor":"next"}
                """#
            let repository = try makeRepository([.success((200, json))])
            let from = Date(timeIntervalSince1970: 1_769_000_000)

            let page = try await repository.transactions(
                accountID: "acc-1",
                query: TransactionQuery(kind: .debit, dates: from...from.addingTimeInterval(86_400)),
                cursor: "abc"
            )

            #expect(page.nextCursor == "next")
            #expect(page.items.first?.amount == Decimal(string: "4.50"))
            #expect(page.items.first?.kind == .debit)
            let url = try #require(StubURLProtocol.requests.first?.url)
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(url.path == "/v1/accounts/acc-1/transactions")
            #expect(items.map(\.name) == ["cursor", "from", "to", "type"])
            #expect(items.first { $0.name == "cursor" }?.value == "abc")
            #expect(items.first { $0.name == "type" }?.value == "debit")
        }

        @Test func aValueThatDoesNotParse_failsInsteadOfGuessing() async throws {
            let json = #"{"items":[{"id":"acc-1","name":"E","number":"1","balance":"12,50","currency":"USD"}]}"#
            let repository = try makeRepository([.success((200, json))])

            await #expect(throws: AppError.unexpected) { try await repository.accounts() }
        }

        @Test(arguments: ["1250.40", "-3", "0.5"])
        func strictDecimal_acceptsTheContractFormat(text: String) {
            #expect(RemoteAccountsRepository.strictDecimal(text) == Decimal(string: text))
        }

        @Test(arguments: ["12,50", "1e3", "", " 1", "1.", "$5"])
        func strictDecimal_refusesAnythingElse(text: String) {
            #expect(RemoteAccountsRepository.strictDecimal(text) == nil)
        }
    }
}
