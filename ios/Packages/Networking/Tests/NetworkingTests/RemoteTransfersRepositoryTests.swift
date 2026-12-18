import Core
import Foundation
import Testing

@testable import Networking

private actor FixedTokens: AccessTokenProviding {
    func validAccessToken() async throws -> String { "access-1" }
    func refreshedAccessToken() async throws -> String { "access-2" }
}

extension StubbedNetwork {
    @Suite struct RemoteTransfersRepositoryTests {
        private let receiptJSON = #"""
            {"id":"trf-1","fromAccountId":"acc-1","toName":"Sam Sample","toAccountNumber":"CF000000000003",
            "amount":"50.00","currency":"USD","createdAt":"2026-01-31T12:00:00.000Z"}
            """#
        private let intent = TransferIntent(
            request: TransferRequest(fromAccountID: "acc-1", destination: .beneficiary(id: "ben-1"), amount: 50)
        )

        private func makeRepository(_ answers: [StubURLProtocol.Answer]) throws -> RemoteTransfersRepository {
            StubURLProtocol.requests = []
            StubURLProtocol.lastBody = nil
            StubURLProtocol.queued = answers
            StubURLProtocol.answer = .success((500, "{}"))
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            let client = APIClient(baseURL: baseURL, session: StubURLProtocol.session())
            return RemoteTransfersRepository(api: AuthorizedAPIClient(client: client, tokens: FixedTokens()))
        }

        @Test func send_postsTheContractBodyAndTheIdempotencyKey() async throws {
            let repository = try makeRepository([.success((201, receiptJSON))])

            let receipt = try await repository.send(intent)

            #expect(receipt.amount == 50)
            #expect(receipt.toName == "Sam Sample")
            let request = try #require(StubURLProtocol.requests.first)
            #expect(request.value(forHTTPHeaderField: "Idempotency-Key") == intent.idempotencyKey)
            let body = try #require(StubURLProtocol.lastBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(json["amount"] as? String == "50.00")
            #expect(json["beneficiaryId"] as? String == "ben-1")
        }

        /// #38: the answer is lost on the way back, the retry carries the same key, and the server
        /// (which keeps keys) returns the first transfer: one transfer, not two.
        @Test func aNetworkFailureThenARetry_sendsOneTransferKey() async throws {
            let repository = try makeRepository([
                .failure(URLError(.networkConnectionLost)), .success((201, receiptJSON)),
            ])

            let receipt = try await SendTransferUseCase(repository: repository) { _ in }.execute(intent)

            #expect(receipt.id == "trf-1")
            let keys = StubURLProtocol.requests.map { $0.value(forHTTPHeaderField: "Idempotency-Key") }
            #expect(keys == [intent.idempotencyKey, intent.idempotencyKey])
        }

        @Test(arguments: [
            (422, "insufficient_funds", TransferError.amount(.insufficientFunds)),
            (422, "over_limit", .amount(.overLimit)), (422, "same_account", .sameAccount),
            (404, "not_found", .notFound), (403, "feature_disabled", .featureDisabled),
            (409, "already_saved", .alreadySaved),
        ])
        func serverCodes_becomeDomainErrors(status: Int, code: String, expected: TransferError) async throws {
            let problem = #"{"status":\#(status),"code":"\#(code)"}"#
            let repository = try makeRepository([.success((status, problem))])

            await #expect(throws: expected) { try await repository.send(intent) }
        }

        @Test func schedule_sendsTheDayAndReadsTheAnswer() async throws {
            let json = #"""
                {"id":"sch-1","fromAccountId":"acc-1","toName":"Sam","amount":"50.00","currency":"USD",
                "executeOn":"2099-01-01"}
                """#
            let repository = try makeRepository([.success((201, json))])
            let day = try Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day().parse("2099-01-01")

            let scheduled = try await repository.schedule(intent.request, on: day)

            #expect(scheduled.id == "sch-1")
            let body = try #require(StubURLProtocol.lastBody)
            let sent = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(sent["executeOn"] as? String == "2099-01-01")
        }

        @Test func removeBeneficiary_acceptsAnEmptyAnswer() async throws {
            let repository = try makeRepository([.success((204, ""))])

            try await repository.removeBeneficiary(id: "ben-1")

            #expect(StubURLProtocol.requests.first?.httpMethod == "DELETE")
        }

        @Test func flags_readTheServer() async throws {
            StubURLProtocol.requests = []
            StubURLProtocol.queued = [.success((200, #"{"scheduledTransfers":true}"#))]
            let baseURL = try #require(URL(string: "https://example.test/v1"))
            let client = APIClient(baseURL: baseURL, session: StubURLProtocol.session())
            let source = RemoteFlagsSource(api: AuthorizedAPIClient(client: client, tokens: FixedTokens()))

            #expect(try await source.fetch() == [.scheduledTransfers: true])
        }
    }
}
