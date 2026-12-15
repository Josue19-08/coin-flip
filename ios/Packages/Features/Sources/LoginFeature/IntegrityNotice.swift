import AppSecurity
import Observation

/// Runs the jailbreak and debugger checks once per launch and holds the warning to show.
///
/// It only warns: nothing in the app waits for it or is blocked by it (`docs/app/security`).
@MainActor @Observable
public final class IntegrityNotice {
    /// The most serious finding, until the user dismisses it.
    public private(set) var finding: IntegrityFinding?

    private let checker: any IntegrityChecking
    private var hasChecked = false

    public init(checker: any IntegrityChecking) {
        self.checker = checker
    }

    public func check() {
        guard !hasChecked else { return }
        hasChecked = true
        finding = checker.findings().first
    }

    public func dismiss() {
        finding = nil
    }
}
