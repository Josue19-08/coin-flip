import LocalAuthentication
import Testing

@testable import AppSecurity

struct BiometricOutcomeTests {
    @Test(arguments: [LAError.Code.userCancel, .systemCancel, .appCancel])
    func closingThePrompt_isACancelNotAFailure(code: LAError.Code) {
        #expect(BiometricOutcome(LAError(code)) == .cancelled)
    }

    @Test func choosingTheFallbackButton_asksForThePin() {
        #expect(BiometricOutcome(LAError(.userFallback)) == .fallback)
    }

    @Test(arguments: [LAError.Code.authenticationFailed, .biometryLockout, .biometryNotEnrolled])
    func otherErrors_areFailures(code: LAError.Code) {
        #expect(BiometricOutcome(LAError(code)) == .failed)
    }

    @Test func anErrorFromElsewhere_isAFailure() {
        struct Other: Error {}
        #expect(BiometricOutcome(Other()) == .failed)
    }
}
