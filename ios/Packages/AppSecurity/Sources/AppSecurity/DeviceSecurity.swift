import LocalAuthentication

/// Facts about the device that decide whether a session may be kept (ADR-010).
public protocol DeviceSecurity: Sendable {
    /// `false` when the device has no passcode: the Keychain cannot protect the session.
    func hasPasscode() -> Bool
}

/// Asks `LocalAuthentication`, which knows whether a passcode is set.
public struct LocalDeviceSecurity: DeviceSecurity {
    public init() {}

    public func hasPasscode() -> Bool {
        var error: NSError?
        // `.deviceOwnerAuthentication` accepts Face ID or passcode, so it is only refused for
        // "no passcode" (and for odd cases, which we treat as "has one" to avoid locking users out).
        if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) { return true }
        return error?.code != LAError.passcodeNotSet.rawValue
    }
}
