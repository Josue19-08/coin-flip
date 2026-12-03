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
        let bundle = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)
        return switch self {
        case .offline: LocalizedStringResource("error.network.offline", bundle: bundle)
        case .sessionExpired: LocalizedStringResource("error.session.expired", bundle: bundle)
        case .serverUnavailable: LocalizedStringResource("error.server.unavailable", bundle: bundle)
        case .unexpected: LocalizedStringResource("error.generic.unexpected", bundle: bundle)
        }
    }
}
