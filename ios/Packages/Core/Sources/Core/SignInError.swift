/// Why signing in failed. Each case has its own message for the user.
public enum SignInError: Error, Equatable, Sendable {
    case invalidCredentials
    case failed(AppError)

    public var feedback: FeedbackMessage {
        switch self {
        case .invalidCredentials:
            FeedbackMessage(kind: .error, text: .core("error.signin.invalid-credentials"))
        case .failed(let error):
            error.feedback
        }
    }
}
