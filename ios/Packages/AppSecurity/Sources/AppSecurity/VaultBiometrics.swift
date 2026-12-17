/// Face ID for step-up confirmations (E2-06), done by reading the vault key's biometric copy, so
/// a hooked Bool cannot confirm a transfer (ADR-013). The sensor only says which one the phone has.
public struct VaultBiometrics: BiometricAuthenticating {
    private let sensor: any BiometricAuthenticating
    private let vault: SessionTokenStore

    public init(sensor: any BiometricAuthenticating = LocalBiometrics(), vault: SessionTokenStore) {
        self.sensor = sensor
        self.vault = vault
    }

    public func availableKind() -> BiometricKind {
        sensor.availableKind()
    }

    public func authenticate(reason: String, fallbackTitle: String?) async -> BiometricOutcome {
        switch await vault.confirmWithBiometrics(reason: reason) {
        case .key: .success
        case .cancelled: .cancelled
        case .failed, .invalidated: .failed
        }
    }
}
