import Foundation

/// A message for the user: what to say and how it should look.
public struct FeedbackMessage: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case success
        case error
        case info
    }

    public let kind: Kind
    /// Carries the key and the bundle that owns it, so any module can display it.
    public let text: LocalizedStringResource

    public init(kind: Kind, text: LocalizedStringResource) {
        self.kind = kind
        self.text = text
    }
}
