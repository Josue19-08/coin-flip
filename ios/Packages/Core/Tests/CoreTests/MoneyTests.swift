import Foundation
import Testing

@testable import Core

struct MoneyTests {
    private let english = Locale(identifier: "en_US")
    private let spanish = Locale(identifier: "es_ES")

    @Test func decimalAddsLikeOnPaper() throws {
        let sum = try #require(Decimal(string: "0.1")) + (try #require(Decimal(string: "0.2")))
        #expect(sum == Decimal(string: "0.3"))
    }

    @Test(arguments: [
        ("1,250.40", "en_US", "1250.4"), ("1250.40", "en_US", "1250.4"),
        ("1.250,40", "es_ES", "1250.4"), ("1250,40", "es_ES", "1250.4"), (" 50 ", "es_ES", "50"),
    ])
    func parse_readsTheUsersLanguage(text: String, locale: String, expected: String) throws {
        #expect(try AmountRules.parse(text, locale: Locale(identifier: locale)) == Decimal(string: expected))
    }

    @Test func parse_refusesEmptyAndNonNumbers() {
        #expect(throws: AmountError.empty) { try AmountRules.parse("  ", locale: english) }
        #expect(throws: AmountError.invalidFormat) { try AmountRules.parse("abc", locale: english) }
    }

    @Test(arguments: [
        ("0", AmountError.notPositive), ("-1", .notPositive), ("10.505", .tooManyDecimals),
        ("5000.01", .overLimit), ("900.01", .insufficientFunds),
    ])
    func validate_refuses(amount: String, error: AmountError) throws {
        let value = try #require(Decimal(string: amount))
        #expect(throws: error) { try AmountRules.validate(value, available: 900) }
    }

    @Test(arguments: ["0.01", "12", "12.5", "900", "900.00"])
    func validate_accepts(amount: String) throws {
        try AmountRules.validate(try #require(Decimal(string: amount)), available: 900)
    }

    @Test func theLimitIsInclusive() throws {
        try AmountRules.validate(5_000, available: 10_000)
    }

    @Test(arguments: [("50", "50.00"), ("1250.4", "1250.40"), ("0.5", "0.50"), ("1234567.89", "1234567.89")])
    func contractString_isAlwaysTwoDecimalsWithAPoint(amount: String, expected: String) throws {
        #expect(try #require(Decimal(string: amount)).contractString == expected)
    }

    @Test func contractString_ignoresTheDeviceLanguage() throws {
        let amount = try AmountRules.parse("1.250,40", locale: spanish)
        #expect(amount.contractString == "1250.40")
    }
}
