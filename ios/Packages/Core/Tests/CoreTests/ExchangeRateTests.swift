import Foundation
import Testing

@testable import Core

@Suite struct ExchangeRateTests {
    // From integers, never from a Double literal: 512.40 is not exact in binary.
    private let rate = ExchangeRate(
        buy: Decimal(51_240) / 100, sell: Decimal(51_890) / 100, changePercent: Decimal(3) / 10)

    @Test func dollarsToLocal_useTheBuyRate() {
        #expect(rate.local(fromUSD: 100) == Decimal(string: "51240"))
    }

    @Test func localToDollars_useTheSellRate_roundedDownToCents() {
        #expect(rate.usd(fromLocal: 100_000) == Decimal(string: "192.71"))
    }

    private struct Failing: ExchangeRateProviding {
        func usdRate() async throws -> ExchangeRate { throw AppError.offline }
    }

    private struct Fixed: ExchangeRateProviding {
        let rate: ExchangeRate
        func usdRate() async throws -> ExchangeRate { rate }
    }

    @MainActor @Test func aFailureOnlyMarksTheRateUnavailable() async {
        let model = ExchangeRateModel(provider: Failing())

        await model.load()

        #expect(model.rate == nil)
        #expect(model.isUnavailable)
    }

    @MainActor @Test func loadsTheRate() async {
        let model = ExchangeRateModel(provider: Fixed(rate: rate))

        await model.load()

        #expect(model.rate == rate)
        #expect(!model.isUnavailable)
    }
}
