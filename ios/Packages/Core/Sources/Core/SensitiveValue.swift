/// A value that must never reach a log in full: a token, a password, an account number (RNF-06).
///
/// Interpolating it, `String(reflecting:)` and `dump` all show only its `description`, so a type
/// that conforms says there what is safe to print.
public protocol SensitiveValue: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {}

extension SensitiveValue {
    public var debugDescription: String { description }
    /// `dump` and the debugger read the stored properties through the mirror: it has none.
    public var customMirror: Mirror { Mirror(self, children: []) }
}
