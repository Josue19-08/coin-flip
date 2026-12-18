import Foundation

/// Why an amount typed by the user cannot be sent (RF-05). Each case has its own message.
public enum AmountError: Error, Equatable, Sendable {
    case empty
    /// Not a number in the user's language ("12,5,0", "abc").
    case invalidFormat
    case notPositive
    /// More decimals than cents.
    case tooManyDecimals
    case overLimit
    case insufficientFunds
}

/// Money rules in the domain: no `Double` anywhere, every amount is a `Decimal` (#35).
public enum AmountRules {
    /// Most a single transfer may move; the server applies the same limit.
    public static let transferLimit = Decimal(5_000)

    /// Reads what the user typed, in their language: "1.250,40" in Spanish, "1,250.40" in English.
    public static func parse(_ text: String, locale: Locale) throws(AmountError) -> Decimal {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw .empty }
        guard let amount = try? Decimal.FormatStyle(locale: locale).parseStrategy.parse(trimmed) else {
            throw .invalidFormat
        }
        return amount
    }

    /// The checks a transfer amount must pass before it is sent.
    public static func validate(_ amount: Decimal, available: Decimal) throws(AmountError) {
        guard amount > 0 else { throw .notPositive }
        guard amount.hasAtMostTwoDecimals else { throw .tooManyDecimals }
        guard amount <= transferLimit else { throw .overLimit }
        guard amount <= available else { throw .insufficientFunds }
    }
}

extension Decimal {
    /// `true` for 12, 12.5 and 12.50; `false` for 12.505.
    public var hasAtMostTwoDecimals: Bool {
        var cents = self * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &cents, 0, .plain)
        return rounded == cents
    }

    /// The API's money format: "1250.40", whatever the user's language (ADR: money as a string).
    public var contractString: String {
        formatted(.number.precision(.fractionLength(2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}
