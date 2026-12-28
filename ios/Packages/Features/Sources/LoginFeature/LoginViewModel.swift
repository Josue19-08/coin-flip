import AppSecurity
import Core
import Foundation
import Observation

/// State and actions of the sign-in screen (ADR-001: the view only reads this).
@MainActor @Observable
public final class LoginViewModel {
    public var username = ""
    /// Lives only here: never stored or logged, and cleared after every attempt (ADR-009).
    public var password = ""
    public private(set) var isSubmitting = false
    public private(set) var error: FeedbackMessage?
    /// `true` when the device has no passcode: signing in is blocked (ADR-010).
    public private(set) var passcodeMissing = false
    /// The first name for "Welcome back, Alex." when a session is saved; `nil` otherwise.
    public let greetingName: String?
    /// The sensor that can open the saved session; `.none` hides the Face ID button.
    public let biometricKind: BiometricKind

    private let signIn: SignInUseCase
    private let device: any DeviceSecurity
    private let pace: LoadingPace
    private let onUseBiometrics: @MainActor () -> Void
    private let onSignedIn: @MainActor () async -> Void

    public init(
        signIn: SignInUseCase,
        device: any DeviceSecurity,
        greetingName: String? = nil,
        biometricKind: BiometricKind = .none,
        pace: LoadingPace = .instant,
        onUseBiometrics: @escaping @MainActor () -> Void = {},
        onSignedIn: @escaping @MainActor () async -> Void
    ) {
        self.signIn = signIn
        self.device = device
        self.pace = pace
        self.greetingName = greetingName
        self.biometricKind = biometricKind
        self.onUseBiometrics = onUseBiometrics
        self.onSignedIn = onSignedIn
        checkDevice()
    }

    public var canSubmit: Bool {
        !passcodeMissing && !isSubmitting && !trimmedUsername.isEmpty && !password.isEmpty
    }

    /// Asks again, e.g. when the user comes back from Settings after setting a passcode.
    public func checkDevice() {
        passcodeMissing = !device.hasPasscode()
    }

    public func submit() async {
        checkDevice()
        guard canSubmit else { return }
        isSubmitting = true
        error = nil
        defer {
            isSubmitting = false
            password = ""
        }
        do {
            let credentials = Credentials(username: trimmedUsername, password: password)
            try await pace.hold { try await signIn.execute(credentials) }
            await onSignedIn()
        } catch let failure as SignInError {
            error = failure.feedback
        } catch {
            // Cancelled: the screen went away, nothing to show.
        }
    }

    /// Shows a message that came from elsewhere, such as "too many wrong PINs".
    func show(_ notice: FeedbackMessage?) {
        error = notice
    }

    /// The Face ID button: opens the unlock screen for the saved session.
    public func useBiometrics() {
        guard biometricKind != .none, !isSubmitting else { return }
        onUseBiometrics()
    }

    private var trimmedUsername: String {
        username.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
