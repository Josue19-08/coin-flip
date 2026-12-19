import Core
import Foundation

/// The quick panel's converter: what an amount is worth in the other currency, for display only.
enum CurrencyConverter {
    struct Currency {
        let code: String
        let symbol: String
    }

    static let dollar = Currency(code: "USD", symbol: "$")
    /// The local currency the sample rate is quoted in: Costa Rican colones.
    static let colon = Currency(code: "CRC", symbol: "₡")

    /// `text` typed in `locale` ("1", "1.5", "1,5" in Spanish); empty counts as zero. Nil when it
    /// is not a number. Dollars use the buy rate; colones the sell rate.
    static func convert(_ text: String, fromDollars: Bool, rate: ExchangeRate, locale: Locale) -> Decimal? {
        guard let amount = amount(text, locale: locale) else { return nil }
        return fromDollars ? rate.local(fromUSD: amount) : rate.usd(fromLocal: amount)
    }

    static func amount(_ text: String, locale: Locale) -> Decimal? {
        let decimal = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        let cleaned = text.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: grouping, with: "")
            .replacingOccurrences(of: decimal, with: ".")
        if cleaned.isEmpty { return 0 }
        guard cleaned.allSatisfy({ $0.isNumber || $0 == "." }), cleaned.filter({ $0 == "." }).count <= 1,
            let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        return value
    }
}
