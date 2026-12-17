import AppSecurity
import Core
import Testing

@testable import LoginFeature

@MainActor
struct SessionFlowTests {
    // MARK: Launch

    @Test func startsOnTheSplash() {
        #expect(FlowHarness().flow.route == .launching)
    }

    @Test func withoutASavedSession_showsTheWelcomeScreen() async {
        let harness = FlowHarness()

        await harness.flow.start()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.loggedOutPath.isEmpty)
    }

    @Test func withASavedSession_opensOnTheSignInScreenWithFaceIDAndTheName() async throws {
        let harness = try await savedSession()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.biometricKind == .faceID)
        #expect(harness.flow.login?.greetingName == "Alex")
    }

    @Test func withoutASavedSession_theSignInScreenHasNoFaceID() async {
        let harness = FlowHarness()
        await harness.flow.start()

        harness.flow.showSignIn()

        #expect(harness.flow.login?.biometricKind == BiometricKind.none)
        #expect(harness.flow.login?.greetingName == nil)
    }

    @Test func firstLaunchAfterInstall_ignoresAndRemovesAnOldSession() async throws {
        let harness = FlowHarness(launchedBefore: false)
        try await harness.store.startSession(.sample, username: "alex.demo")

        await harness.flow.start()

        #expect(harness.flow.loggedOutPath.isEmpty)
        #expect(try await harness.store.refreshToken() == nil)
    }

    // MARK: Face ID

    @Test func theFaceIDButton_opensTheUnlockScreen() async throws {
        let harness = try await savedSession()

        harness.flow.login?.useBiometrics()

        #expect(harness.flow.loggedOutPath == [.signIn, .unlock])
    }

    @Test func faceIDThatPasses_opensTheVaultAndEntersTheApp() async throws {
        let harness = try await savedSession()
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.faceID.reads == 1)
        #expect(await harness.store.isUnlocked)
        #expect(harness.flow.route == .ready)
        #expect(harness.flow.login == nil)
    }

    @Test(arguments: [BiometricOutcome.cancelled, .fallback])
    func faceIDThatIsClosed_staysWithAWayBackAndNoError(outcome: BiometricOutcome) async throws {
        // Without a PIN there is nothing to fall back to: the screen offers Back.
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(outcome: outcome)), pin: nil)
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.loggedOutPath == [.signIn, .unlock])
        #expect(harness.flow.unlockAttemptFailed)
        #expect(harness.flow.unlockError == nil)
    }

    @Test func faceIDThatFails_saysWhy() async throws {
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(outcome: .failed)))
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.unlockAttemptFailed)
        #expect(harness.flow.unlockError?.kind == .error)
    }

    @Test func back_returnsToTheSignInScreen() async throws {
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(outcome: .cancelled)))
        harness.flow.login?.useBiometrics()
        await harness.flow.unlock()

        harness.flow.leaveUnlock()

        #expect(harness.flow.loggedOutPath == [.signIn])
    }

    @Test func whenTheSessionExpired_faceIDGoesToSignInAndSaysWhy() async throws {
        let harness = try await savedSession(FlowHarness(refresh: FakeRefresh(result: .failure(.sessionExpired))))
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.error == AppError.sessionExpired.feedback)
        #expect(harness.flow.login?.biometricKind == BiometricKind.none)
        #expect(!harness.flow.hasSavedSession)
        #expect(try await harness.store.refreshToken() == nil)
    }

    @Test func whenOffline_faceIDStaysAndSaysWhy() async throws {
        let harness = try await savedSession(FlowHarness(refresh: FakeRefresh(result: .failure(.offline))))
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.unlockError == AppError.offline.feedback)
    }

    @Test func withoutBiometricsOnTheDevice_theSignInScreenHasNoFaceID() async throws {
        let harness = try await savedSession(FlowHarness(biometrics: FakeBiometrics(kind: .none)))

        #expect(harness.flow.login?.biometricKind == BiometricKind.none)
    }

    // MARK: Profile

    @Test func afterSigningIn_theProfileIsFetchedAndKept() async throws {
        let harness = FlowHarness()
        try await harness.store.startSession(.sample, username: "alex.demo")

        await harness.flow.refreshProfile()

        #expect(harness.flow.profile == UserProfile(displayName: "Alex Demo"))
        #expect(try await harness.store.profile() == UserProfile(displayName: "Alex Demo"))
    }

    @Test func whenTheProfileCannotBeRead_theGreetingHasNoName() async throws {
        let harness = FlowHarness(profiles: FakeProfiles(result: .failure(.offline)))
        try await harness.store.startSession(.sample, username: "alex.demo")

        await harness.flow.refreshProfile()

        #expect(harness.flow.profile == nil)
    }

    // MARK: Password and sign-out

    @Test func signingIn_showsTheApp() async throws {
        let harness = FlowHarness()
        await harness.flow.start()
        harness.flow.showSignIn()
        let login = try #require(harness.flow.login)
        login.username = "alex.demo"
        login.password = "coinflip-demo"

        await login.submit()

        #expect(harness.flow.route == .creatingPin)
        #expect(harness.flow.loggedOutPath.isEmpty)
        #expect(try await harness.store.refreshToken() == "refresh-1")
    }

    @Test func signOut_keepsTheAccountRememberedForFaceID() async throws {
        let harness = try await savedSession()
        await harness.flow.unlock()

        await harness.flow.signOut()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.biometricKind == .faceID)
        #expect(harness.flow.login?.greetingName == "Alex")
        #expect(await harness.store.accessToken() == nil)
        #expect(await !harness.store.isUnlocked)
        #expect(try await harness.store.hasSession())
    }

    @Test func afterSigningOut_faceIDOpensTheSameAccountAgain() async throws {
        let harness = try await savedSession()
        await harness.flow.unlock()
        await harness.flow.signOut()

        harness.flow.login?.useBiometrics()
        await harness.flow.unlock()

        #expect(harness.flow.route == .ready)
    }

    @Test func forgetDevice_wipesTheSessionSoFaceIDIsNoLongerOffered() async throws {
        let harness = try await savedSession()
        harness.flow.login?.username = "alex.demo"

        await harness.flow.forgetDevice()
        harness.flow.showSignIn()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.login?.username == "")
        #expect(harness.flow.login?.biometricKind == BiometricKind.none)
        #expect(await harness.store.accessToken() == nil)
        #expect(try await !harness.store.hasSession())
        #expect(try await harness.store.profile() == nil)
        #expect(try await !harness.pins.hasPin())
        #expect(!harness.faceID.hasKey)
    }

    @Test func aNewFaceInSettings_asksForThePasswordAndSaysWhy() async throws {
        let harness = try await savedSession()
        harness.faceID.enrollNewFace()
        harness.flow.login?.useBiometrics()

        await harness.flow.unlock()

        #expect(harness.flow.loggedOutPath == [.signIn])
        #expect(harness.flow.login?.error?.kind == .info)
        #expect(try await !harness.store.hasSession())
    }
}
