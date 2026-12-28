import Core
import Foundation
import Testing

@testable import AppSecurity

private struct StubBiometrics: BiometricAuthenticating {
    var kind: BiometricKind = .faceID
    var outcome: BiometricOutcome = .success
    func availableKind() -> BiometricKind { kind }
    func authenticate(reason: String, fallbackTitle: String?) async -> BiometricOutcome { outcome }
}

@MainActor
struct StepUpControllerTests {
    private let pins = PinStore(secrets: InMemorySecretStore(), iterations: 1_000)
    private var lockedOut = LockFlag()

    final class LockFlag {
        var value = false
    }

    private func makeController(
        _ biometrics: StubBiometrics = StubBiometrics(),
        withPin: Bool = true
    ) async throws -> StepUpController {
        if withPin { try await pins.create("408215") }
        let flag = lockedOut
        return StepUpController(biometrics: biometrics, pins: pins) { flag.value = true }
    }

    /// Starts a confirmation and waits until it asks for the PIN.
    private func confirmUntilPin(_ controller: StepUpController) async -> Task<StepUpResult, Never> {
        let task = Task { await controller.confirm(reason: "Send 50.00") }
        for _ in 0..<1_000 where controller.pinRequest == nil {
            await Task.yield()
        }
        return task
    }

    @Test func faceIDThatPasses_confirms() async throws {
        let controller = try await makeController()

        #expect(await controller.confirm(reason: "Send 50.00") == .confirmed)
        #expect(controller.pinRequest == nil)
    }

    @Test func faceIDThatIsCancelled_cancelsWithoutAskingForThePin() async throws {
        let controller = try await makeController(StubBiometrics(outcome: .cancelled))

        #expect(await controller.confirm(reason: "Send 50.00") == .cancelled)
        #expect(controller.pinRequest == nil)
    }

    @Test(arguments: [BiometricOutcome.failed, .fallback])
    func faceIDThatDoesNotGetIn_asksForThePin(outcome: BiometricOutcome) async throws {
        let controller = try await makeController(StubBiometrics(outcome: outcome))

        let task = await confirmUntilPin(controller)
        #expect(controller.pinRequest?.reason == "Send 50.00")
        await controller.submitPin("408215")

        #expect(await task.value == .confirmed)
        #expect(controller.pinRequest == nil)
    }

    @Test func withoutBiometrics_goesStraightToThePin() async throws {
        let controller = try await makeController(StubBiometrics(kind: .none))

        let task = await confirmUntilPin(controller)
        await controller.submitPin("408215")

        #expect(await task.value == .confirmed)
    }

    @Test func aWrongPin_saysHowManyAttemptsAreLeftAndKeepsWaiting() async throws {
        let controller = try await makeController(StubBiometrics(outcome: .failed))
        let task = await confirmUntilPin(controller)

        await controller.submitPin("000001")
        #expect(controller.pinRequest?.attemptsLeft == 2)
        await controller.submitPin("408215")

        #expect(await task.value == .confirmed)
    }

    @Test func threeWrongPins_lockOutAndEndTheSession() async throws {
        let controller = try await makeController(StubBiometrics(outcome: .failed))
        let task = await confirmUntilPin(controller)

        for pin in ["000001", "000002", "000003"] { await controller.submitPin(pin) }

        #expect(await task.value == .lockedOut)
        #expect(lockedOut.value)
        #expect(try await !pins.hasPin())
    }

    /// The check is held on screen (`LoadingPace`): closing the sheet then must not skip the lockout.
    @Test func closingTheSheetDuringTheThirdWrongPin_stillLocksOut() async throws {
        try await pins.create("408215")
        let flag = lockedOut
        let controller = StepUpController(
            biometrics: StubBiometrics(outcome: .failed), pins: pins,
            pace: LoadingPace(minimum: .milliseconds(300))
        ) { flag.value = true }
        let task = await confirmUntilPin(controller)
        for pin in ["000001", "000002"] { await controller.submitPin(pin) }

        let third = Task { await controller.submitPin("000003") }
        try await Task.sleep(for: .milliseconds(100))
        controller.cancelPin()
        await third.value

        #expect(lockedOut.value)
        _ = await task.value
    }

    @Test func closingThePinSheet_cancels() async throws {
        let controller = try await makeController(StubBiometrics(outcome: .failed))
        let task = await confirmUntilPin(controller)

        controller.cancelPin()

        #expect(await task.value == .cancelled)
    }

    @Test func withNeitherFaceIDNorAPin_cancels() async throws {
        let controller = try await makeController(StubBiometrics(outcome: .failed), withPin: false)

        #expect(await controller.confirm(reason: "Send 50.00") == .cancelled)
    }
}
