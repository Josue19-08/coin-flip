import Core
import Observation

/// How a step-up confirmation ended.
public enum StepUpResult: Equatable, Sendable {
    /// The owner confirmed: the sensitive action may go ahead.
    case confirmed
    /// The user backed out, or there was no way to confirm. The action must not run.
    case cancelled
    /// The third wrong PIN: the session was wiped. The action must not run.
    case lockedOut
}

/// Asks the owner to confirm a sensitive action (a transfer, a card change). Any feature gets one
/// injected and awaits the answer; tests pass a fake.
@MainActor
public protocol StepUpConfirming: AnyObject {
    func confirm(reason: String) async -> StepUpResult
}

/// What the PIN sheet shows while a confirmation waits for the PIN.
public struct StepUpPinRequest: Identifiable, Equatable, Sendable {
    public let id: Int
    public let reason: String
    /// Set after a wrong PIN.
    public let attemptsLeft: Int?
}

/// Face ID first, then the app PIN (RF-02, RF-05). One confirmation at a time.
///
/// When Face ID does not get in, `pinRequest` is set and the app shows the PIN sheet; the sheet
/// calls `submitPin` or `cancelPin`, and `confirm` returns once one of them settles it.
@MainActor @Observable
public final class StepUpController: StepUpConfirming {
    public private(set) var pinRequest: StepUpPinRequest?

    private let biometrics: any BiometricAuthenticating
    private let pins: PinStore
    private let onLockedOut: @MainActor () async -> Void
    private let pace: LoadingPace
    private var pending: CheckedContinuation<StepUpResult, Never>?
    private var requestCount = 0

    /// `onLockedOut` ends the session (the app's root router does it).
    public init(
        biometrics: any BiometricAuthenticating,
        pins: PinStore,
        pace: LoadingPace = .instant,
        onLockedOut: @escaping @MainActor () async -> Void
    ) {
        self.biometrics = biometrics
        self.pins = pins
        self.pace = pace
        self.onLockedOut = onLockedOut
    }

    public func confirm(reason: String) async -> StepUpResult {
        guard pending == nil else { return .cancelled }
        let hasPin = (try? await pins.hasPin()) ?? false
        if biometrics.availableKind() != .none {
            switch await biometrics.authenticate(reason: reason, fallbackTitle: nil) {
            case .success: return .confirmed
            case .cancelled: return .cancelled
            case .fallback, .failed: break
            }
        }
        guard hasPin else { return .cancelled }
        return await withCheckedContinuation { continuation in
            pending = continuation
            requestCount += 1
            pinRequest = StepUpPinRequest(id: requestCount, reason: reason, attemptsLeft: nil)
        }
    }

    /// The PIN sheet finished typing.
    public func submitPin(_ pin: String) async {
        guard let request = pinRequest else { return }
        let check = (try? await pace.hold { try await pins.verify(pin) }) ?? .lockedOut
        // A lockout already wiped the PIN, so it counts even if the sheet was closed meanwhile.
        if check == .lockedOut {
            finish(.lockedOut)
            await onLockedOut()
            return
        }
        guard pinRequest?.id == request.id else { return }
        switch check {
        case .correct:
            finish(.confirmed)
        case .wrong(let attemptsLeft):
            pinRequest = StepUpPinRequest(id: request.id, reason: request.reason, attemptsLeft: attemptsLeft)
        case .lockedOut:
            finish(.lockedOut)
            await onLockedOut()
        }
    }

    /// The PIN sheet was closed.
    public func cancelPin() {
        finish(.cancelled)
    }

    private func finish(_ result: StepUpResult) {
        pinRequest = nil
        pending?.resume(returning: result)
        pending = nil
    }
}
