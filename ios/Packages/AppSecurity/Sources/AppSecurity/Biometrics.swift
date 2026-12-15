import LocalAuthentication

/// Which biometric sensor the device can use right now.
public enum BiometricKind: Equatable, Sendable {
    /// No sensor, or none enrolled.
    case none
    case faceID
    case touchID
}

/// How a biometric prompt ended.
public enum BiometricOutcome: Equatable, Sendable {
    case success
    /// The user (or the system) closed the prompt. Not a failure: nothing to report.
    case cancelled
    /// The user chose the prompt's fallback button (the app PIN).
    case fallback
    /// Not recognised, locked out after too many tries, or not available.
    case failed
}

/// Face ID / Touch ID behind a protocol, so tests use a fake (the simulator has no face).
public protocol BiometricAuthenticating: Sendable {
    func availableKind() -> BiometricKind
    /// Shows the system prompt. `fallbackTitle` is the prompt's second button; `nil` hides it.
    func authenticate(reason: String, fallbackTitle: String?) async -> BiometricOutcome
}

/// The real sensor, through `LocalAuthentication`.
///
/// It only answers "the owner is here": the result is a value inside the app, so it gates the
/// screen, while the session itself stays protected by the Keychain (ADR-004).
public struct LocalBiometrics: BiometricAuthenticating {
    public init() {}

    public func availableKind() -> BiometricKind {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return .none }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        default: return .none
        }
    }

    public func authenticate(reason: String, fallbackTitle: String?) async -> BiometricOutcome {
        let context = LAContext()
        // An empty title hides the fallback button.
        context.localizedFallbackTitle = fallbackTitle ?? ""
        do {
            let passed = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            )
            return passed ? .success : .failed
        } catch {
            return BiometricOutcome(error)
        }
    }
}

extension BiometricOutcome {
    /// Maps a `LocalAuthentication` error to what the app does next.
    init(_ error: any Error) {
        guard let error = error as? LAError else {
            self = .failed
            return
        }
        switch error.code {
        case .userCancel, .systemCancel, .appCancel: self = .cancelled
        case .userFallback: self = .fallback
        default: self = .failed
        }
    }
}
