import Core
import Foundation
import Testing

@testable import AccountsFeature

@MainActor
struct QuickPanelTests {
    @Test func history_opensTheFirstAccount_onceLoaded() async {
        let flow = AccountsFlow(repository: FakeAccounts(.success([.everyday])), masker: FakeMasker()) {}
        flow.showHistory()
        #expect(flow.path.isEmpty)

        await flow.accounts.load()
        flow.path = [.transactions(accountID: "other")]
        flow.showHistory()

        #expect(flow.path == [.transactions(accountID: "a")])
    }

    @Test func theTab_staysWithinReach() {
        #expect(QuickAccessModifier.clamped(-1) == 0.15)
        #expect(QuickAccessModifier.clamped(0.5) == 0.5)
        #expect(QuickAccessModifier.clamped(2) == 0.85)
    }
}

struct CurrencyConverterTests {
    private let rate = ExchangeRate(buy: Decimal(51_240) / 100, sell: Decimal(51_890) / 100, changePercent: 0)
    private let spanish = Locale(identifier: "es_CR")
    private let english = Locale(identifier: "en_US")

    @Test func oneDollar_isWorthTheBuyRateInColones() {
        #expect(CurrencyConverter.convert("1", fromDollars: true, rate: rate, locale: english) == rate.buy)
    }

    @Test func theAmount_isReadInTheUsersLanguage() {
        #expect(CurrencyConverter.amount("2,5", locale: spanish) == Decimal(25) / 10)
        #expect(CurrencyConverter.amount("1,000.5", locale: english) == Decimal(10_005) / 10)
    }

    @Test func colones_useTheSellRate() {
        #expect(CurrencyConverter.convert("518.90", fromDollars: false, rate: rate, locale: english) == 1)
    }

    @Test func anEmptyField_isZero_andTextIsNotANumber() {
        #expect(CurrencyConverter.amount("", locale: english) == 0)
        #expect(CurrencyConverter.amount("abc", locale: english) == nil)
        #expect(CurrencyConverter.amount("1.2.3", locale: english) == nil)
    }
}
