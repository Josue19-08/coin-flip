import Core
import LegacyMasking

/// Adapter from Swift's `AccountMasker` to the Objective-C class (ADR-006): the only code of the app
/// that touches Objective-C.
public struct LegacyAccountMasker: AccountMasker {
    public init() {}

    public func maskedAccountNumber(_ number: String) -> String {
        LegacyNumberMasker.maskedAccountNumber(number)
    }

    public func maskedCardNumber(_ number: String) -> String {
        LegacyNumberMasker.maskedCardNumber(number)
    }
}
