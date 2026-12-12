import Foundation

/// Failures that any feature can run into. Each one has its own user message.
public enum AppError: Error, Equatable, Sendable, CaseIterable {
    case offline
    case sessionExpired
    case serverUnavailable
    case unexpected

    /// What the user reads. Never includes technical details or sensitive data.
    public var feedback: FeedbackMessage {
        FeedbackMessage(kind: .error, text: text)
    }

    private var text: LocalizedStringResource {
        switch self {
        case .offline: .core("error.network.offline")
        case .sessionExpired: .core("error.session.expired")
        case .serverUnavailable: .core("error.server.unavailable")
        case .unexpected: .core("error.generic.unexpected")
        }
    }
}
