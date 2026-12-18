import Core
import Foundation
import Testing

@testable import Networking

extension StubbedNetwork {
    @Suite struct RemoteExchangeRateProviderTests {
        private func provider(_ status: Int, _ json: String) throws -> RemoteExchangeRateProvider {
            StubURLProtocol.requests = []
            StubURLProtocol.queued = [.success((status, json))]
            StubURLProtocol.answer = .success((500, "{}"))
            return RemoteExchangeRateProvider(
                client: APIClient(
                    baseURL: try #require(URL(string: "https://example.test/v1")),
                    session: StubURLProtocol.session()))
        }

        @Test func readsTheRateAsDecimals_withoutAToken() async throws {
            let json = #"{"currency":"USD","buy":"512.40","sell":"518.90","changePercent":"0.3","sample":true}"#

            let rate = try await provider(200, json).usdRate()

            #expect(
                rate
                    == ExchangeRate(
                        buy: Decimal(51_240) / 100, sell: Decimal(51_890) / 100,
                        changePercent: Decimal(3) / 10))
            let request = try #require(StubURLProtocol.requests.first)
            #expect(request.url?.path == "/v1/rates/usd")
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        }

        @Test func refusesAmountsWithAComma() async throws {
            let json = #"{"buy":"512,40","sell":"518.90","changePercent":"0.3"}"#

            await #expect(throws: AppError.self) { try await provider(200, json).usdRate() }
        }
    }
}
