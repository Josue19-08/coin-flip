import AppSecurity
import Core
import DesignSystem
import Foundation
import Observation

/// Creating the app PIN right after the first sign-in: type it, then type it again (ADR-011).
@MainActor @Observable
public final class CreatePinModel {
    public private(set) var input = PinInput(length: PinStore.length)
    public private(set) var error: FeedbackMessage?
    /// `false` while the first entry is typed, `true` while it is repeated.
    public private(set) var isConfirming = false
    public private(set) var isSaving = false

    /// The first entry, kept only until the second one is checked.
    private var firstEntry: String?
    private let pins: PinStore
    private let pace: LoadingPace
    private let vaultKey: @Sendable () async -> Data?
    private let onCreated: @MainActor () -> Void

    /// `vaultKey` gives the open vault's key, which the new PIN keeps (ADR-013).
    init(
        pins: PinStore,
        pace: LoadingPace = .instant,
        vaultKey: @escaping @Sendable () async -> Data?,
        onCreated: @escaping @MainActor () -> Void
    ) {
        self.pins = pins
        self.pace = pace
        self.vaultKey = vaultKey
        self.onCreated = onCreated
    }

    public func press(_ key: PinKey) async {
        guard !isSaving else { return }
        if case .digit = key { error = nil }
        guard input.apply(key) else { return }
        let entry = input.value
        input.clear()
        if let firstEntry {
            await confirm(entry, against: firstEntry)
        } else {
            choose(entry)
        }
    }

    private func choose(_ entry: String) {
        do {
            try PinStore.validate(entry)
            firstEntry = entry
            isConfirming = true
        } catch {
            self.error = FeedbackMessage(kind: .error, text: .login("pin.error.too-simple"))
        }
    }

    private func confirm(_ entry: String, against first: String) async {
        firstEntry = nil
        isConfirming = false
        guard entry == first else {
            error = FeedbackMessage(kind: .error, text: .login("pin.error.mismatch"))
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            let key = await vaultKey()
            try await pace.hold { try await pins.create(entry, protecting: key) }
            onCreated()
        } catch {
            self.error = AppError.unexpected.feedback
        }
    }
}

/// Unlocking with the app PIN after Face ID did not get in.
@MainActor @Observable
public final class PinUnlockModel {
    public private(set) var input = PinInput(length: PinStore.length)
    public private(set) var error: FeedbackMessage?
    public private(set) var isChecking = false
    /// The sensor of the keypad's bottom-left key; `.none` leaves it empty.
    public let biometricKind: BiometricKind

    private let pins: PinStore
    private let pace: LoadingPace
    private let onCorrect: @MainActor (String) async -> FeedbackMessage?
    private let onLockedOut: @MainActor () async -> Void
    private let onUseBiometrics: @MainActor () -> Void

    /// `onCorrect` opens the vault with the PIN, resumes the session and returns why it failed.
    init(
        pins: PinStore,
        biometricKind: BiometricKind,
        pace: LoadingPace = .instant,
        onCorrect: @escaping @MainActor (String) async -> FeedbackMessage?,
        onLockedOut: @escaping @MainActor () async -> Void,
        onUseBiometrics: @escaping @MainActor () -> Void
    ) {
        self.pins = pins
        self.pace = pace
        self.biometricKind = biometricKind
        self.onCorrect = onCorrect
        self.onLockedOut = onLockedOut
        self.onUseBiometrics = onUseBiometrics
    }

    public func press(_ key: PinKey) async {
        guard !isChecking else { return }
        if key == .biometrics {
            if biometricKind != .none { onUseBiometrics() }
            return
        }
        guard input.apply(key) else { return }
        let entry = input.value
        input.clear()
        isChecking = true
        defer { isChecking = false }
        error = nil
        do {
            switch try await pins.verify(entry) {
            case .correct:
                error = await onCorrect(entry)
            case .wrong(let attemptsLeft):
                await pace.pause()
                error = FeedbackMessage(kind: .error, text: .login("pin.error.wrong \(attemptsLeft)"))
            case .lockedOut:
                await pace.pause()
                await onLockedOut()
            }
        } catch {
            await onLockedOut()
        }
    }
}
