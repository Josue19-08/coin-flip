import Foundation
import Observation

/// The US dollar's sample rate, in local currency units per dollar (RF-11).
public struct ExchangeRate: Equatable, Sendable {
    /// What the bank pays for 1 USD.
    public let buy: Decimal
    /// What the bank charges for 1 USD.
    public let sell: Decimal
    /// Change since yesterday, in percent.
    public let changePercent: Decimal

    public init(buy: Decimal, sell: Decimal, changePercent: Decimal) {
        self.buy = buy
        self.sell = sell
        self.changePercent = changePercent
    }

    /// Local currency received for `dollars` (the bank buys them).
    public func local(fromUSD dollars: Decimal) -> Decimal {
        dollars * buy
    }

    /// Dollars received for `local` currency (the bank sells them), rounded to cents.
    public func usd(fromLocal local: Decimal) -> Decimal {
        guard sell > 0 else { return .zero }
        var exact = local / sell
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, 2, .down)
        return rounded
    }
}

/// The public rate, without a session. Implemented by `Networking`; throws `AppError`.
public protocol ExchangeRateProviding: Sendable {
    func usdRate() async throws -> ExchangeRate
}

/// One shared, quiet loader: the sign-in ticker and the quick panel read the same value, and a
/// failure only hides the rate, it never blocks a screen.
@MainActor @Observable
public final class ExchangeRateModel {
    public private(set) var rate: ExchangeRate?
    public private(set) var isUnavailable = false

    private let provider: any ExchangeRateProviding

    public init(provider: any ExchangeRateProviding) {
        self.provider = provider
    }

    /// Loads once; a later call retries only after a failure.
    public func load() async {
        guard rate == nil else { return }
        do {
            rate = try await provider.usdRate()
            isUnavailable = false
        } catch {
            isUnavailable = true
        }
    }
}
