import AppSecurity
import Core
import DesignSystem
import Testing

@testable import LoginFeature

@MainActor
struct PinAndAutoLockTests {
    // MARK: PIN

    private func enterPin(_ pin: String, into press: (PinKey) async -> Void) async {
        for digit in pin.compactMap(\.wholeNumberValue) { await press(.digit(digit)) }
    }

    @Test func faceIDWithoutAPinYet_asksToCreateOne() async throws {
        let harness = try await savedSession(pin: nil)
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.route == .creatingPin)
    }

    @Test func creatingAPin_typedTwice_entersTheApp() async throws {
        let harness = try await savedSession(pin: nil)
        await harness.flow.unlock()
        let model = try #require(harness.flow.pinCreation)

        await enterPin("408215", into: model.press)
        #expect(model.isConfirming)
        await enterPin("408215", into: model.press)

        #expect(harness.flow.route == .ready)
        #expect(try await harness.pins.verify("408215") == .correct)
    }

    @Test func creatingAPin_thatDiffers_startsAgain() async throws {
        let harness = try await savedSession(pin: nil)
        await harness.flow.unlock()
        let model = try #require(harness.flow.pinCreation)

        await enterPin("408215", into: model.press)
        await enterPin("408216", into: model.press)

        #expect(harness.flow.route == .creatingPin)
        #expect(!model.isConfirming)
        #expect(model.error != nil)
        #expect(try await !harness.pins.hasPin())
    }

    @Test func creatingAPin_thatIsTooSimple_isRefused() async throws {
        let harness = try await savedSession(pin: nil)
        await harness.flow.unlock()
        let model = try #require(harness.flow.pinCreation)

        await enterPin("123456", into: model.press)

        #expect(!model.isConfirming)
        #expect(model.error != nil)
    }

    @Test func faceIDThatFails_offersThePin() async throws {
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(outcome: .failed)))
        harness.flow.login?.useBiometrics()
        await harness.flow.unlock()

        harness.flow.showPinEntry()

        #expect(harness.flow.loggedOutPath == [.signIn, .pin])
        #expect(harness.flow.pinUnlock != nil)
    }

    @Test func theRightPin_entersTheApp() async throws {
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(outcome: .failed)))
        harness.flow.showPinEntry()
        let model = try #require(harness.flow.pinUnlock)

        await enterPin("408215", into: model.press)

        #expect(harness.flow.route == .ready)
    }

    @Test func threeWrongPins_wipeTheSessionAndSayWhy() async throws {
        let harness = try await savedSession()
        harness.flow.showPinEntry()
        let model = try #require(harness.flow.pinUnlock)

        await enterPin("000001", into: model.press)
        #expect(model.error != nil)
        await enterPin("000002", into: model.press)
        await enterPin("000003", into: model.press)

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.error != nil)
        #expect(harness.flow.login?.biometricKind == BiometricKind.none)
        #expect(try await harness.store.refreshToken() == nil)
        #expect(try await !harness.pins.hasPin())
    }

    @Test func forgotPin_signsOutAndShowsTheSignInScreen() async throws {
        let harness = try await savedSession()
        harness.flow.showPinEntry()

        await harness.flow.forgotPin()

        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(try await harness.store.refreshToken() == nil)
        #expect(try await !harness.pins.hasPin())
    }

    @Test func anotherAccountsPasswordSignIn_needsItsOwnPin() async throws {
        let harness = try await savedSession()
        let login = try #require(harness.flow.login)
        login.username = "sam.demo"
        login.password = "coinflip-demo"

        await login.submit()

        #expect(harness.flow.route == .creatingPin)
    }

    @Test func theRememberedAccountsPasswordSignIn_entersWithoutAPinAndKeepsIt() async throws {
        let harness = try await savedSession()
        let login = try #require(harness.flow.login)
        login.username = "alex.demo"
        login.password = "coinflip-demo"

        await login.submit()
        #expect(harness.flow.route == .ready)
        #expect(harness.faceID.reads == 0)

        // Signed out again, the old PIN still opens the session.
        await harness.flow.signOut()
        harness.flow.showPinEntry()
        let model = try #require(harness.flow.pinUnlock)
        await enterPin("408215", into: model.press)
        #expect(harness.flow.route == .ready)
    }

    // MARK: Auto-lock

    private func signedIn() async throws -> FlowHarness {
        let harness = try await savedSession()
        await harness.flow.unlock()
        #expect(harness.flow.route == .ready)
        return harness
    }

    @Test func twentyNineSecondsInTheBackground_doNotLock() async throws {
        let harness = try await signedIn()

        harness.flow.didLeaveForeground()
        harness.time.advance(29)
        harness.flow.didReturnToForeground()

        #expect(harness.flow.route == .ready)
    }

    @Test func thirtySecondsInTheBackground_lockToTheSignInScreen() async throws {
        let harness = try await signedIn()

        harness.flow.didLeaveForeground()
        harness.time.advance(30)
        harness.flow.didReturnToForeground()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.biometricKind == .faceID)
        #expect(try await harness.store.refreshToken() == "refresh-1")
    }

    @Test func fiveMinutesWithoutATouch_lock() async throws {
        let harness = try await signedIn()

        harness.time.advance(299)
        harness.flow.checkIdle()
        #expect(harness.flow.route == .ready)

        harness.time.advance(1)
        harness.flow.checkIdle()
        #expect(harness.flow.route == .loggedOut)
    }

    @Test func aTouch_restartsTheIdleTime() async throws {
        let harness = try await signedIn()

        harness.time.advance(240)
        harness.flow.userDidInteract()
        harness.time.advance(240)
        harness.flow.checkIdle()

        #expect(harness.flow.route == .ready)
    }
}
