import Core
import Foundation
import LegacyMasking

/// Adapter from Swift's `AccountMasker` to the Objective-C class (ADR-006): the only code of the app
/// that touches Objective-C.
///
/// `@objc` and `NSObject` also make it visible the other way round, so Objective-C code can use the
/// same masking the Swift screens use.
@objc(CFLAccountMasker)
public final class LegacyAccountMasker: NSObject, AccountMasker {
    @objc
    public func maskedAccountNumber(_ number: String) -> String {
        LegacyNumberMasker.maskedAccountNumber(number)
    }

    @objc
    public func maskedCardNumber(_ number: String) -> String {
        LegacyNumberMasker.maskedCardNumber(number)
    }
}
