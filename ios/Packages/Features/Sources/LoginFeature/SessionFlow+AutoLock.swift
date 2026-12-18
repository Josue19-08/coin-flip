import Foundation

/// Auto-lock (#23): 30 s in the background or 5 min without a touch return to the sign-in
/// screen, keeping the saved session for Face ID or the PIN.
extension SessionFlow {
    /// The app left the foreground (inactive or background).
    public func didLeaveForeground() {
        guard route == .ready, backgroundedAt == nil else { return }
        backgroundedAt = time.now()
    }

    /// The app is active again: locks if it stayed away 30 s or more.
    public func didReturnToForeground() {
        defer {
            backgroundedAt = nil
            lastInteraction = time.now()
        }
        guard route == .ready, let backgroundedAt else { return }
        if time.now().timeIntervalSince(backgroundedAt) >= Self.backgroundLockDelay { lock() }
    }

    /// Any touch inside the app.
    public func userDidInteract() {
        lastInteraction = time.now()
    }

    /// Called every few seconds while signed in: locks after 5 min without a touch.
    public func checkIdle() {
        guard route == .ready else { return }
        if time.now().timeIntervalSince(lastInteraction) >= Self.idleLockDelay { lock() }
    }
}
