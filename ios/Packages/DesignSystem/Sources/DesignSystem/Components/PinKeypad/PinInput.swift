/// A key on the PIN keypad.
public enum PinKey: Equatable, Sendable {
    case digit(Int)
    case delete
    /// The bottom-left key: asks for Face ID / Touch ID again.
    case biometrics
}

/// What the user has typed on the PIN keypad.
///
/// It never shows its digits when printed, dumped or logged: `description` and the mirror only
/// say how many there are. Only `value` returns them, for the verifier.
public struct PinInput: Equatable, Sendable {
    public let length: Int
    private var digits: String = ""

    public init(length: Int) {
        self.length = max(1, length)
    }

    public var count: Int { digits.count }
    public var isComplete: Bool { digits.count == length }
    /// The typed PIN. Pass it straight to the verifier and `clear()` afterwards.
    public var value: String { digits }

    /// Applies a key and returns `true` when that key completed the PIN.
    @discardableResult
    public mutating func apply(_ key: PinKey) -> Bool {
        switch key {
        case .digit(let digit):
            guard !isComplete, (0...9).contains(digit) else { return false }
            digits.append(String(digit))
            return isComplete
        case .delete:
            if !digits.isEmpty { digits.removeLast() }
            return false
        case .biometrics:
            return false
        }
    }

    public mutating func clear() {
        digits = ""
    }
}

extension PinInput: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "PinInput(\(count) of \(length))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["count": count, "length": length]) }
}
