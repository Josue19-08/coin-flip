import Foundation

/// Tells the current time. Injected so the auto-lock rules can be tested without waiting.
public protocol TimeSource: Sendable {
    func now() -> Date
}

public struct SystemTimeSource: TimeSource {
    public init() {}

    public func now() -> Date { Date() }
}
