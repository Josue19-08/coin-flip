import AppSecurity
import Core
import Testing

@testable import LoginFeature

@MainActor
struct SessionFlowTests {
    @Test func startsOnTheSplash() {
        #expect(FlowHarness().flow.route == .launching)
    }

    @Test func withoutASavedSession_showsTheLoggedOutScreens() async {
        let harness = FlowHarness()

        await harness.flow.start()

        #expect(harness.flow.route == .loggedOut)
    }

    @Test func withASavedSession_showsTheLockedScreen() async throws {
        let harness = FlowHarness()
        try await harness.store.save(.sample)

        await harness.flow.start()

        #expect(harness.flow.route == .locked)
    }

    @Test func firstLaunchAfterInstall_ignoresAndRemovesAnOldSession() async throws {
        let harness = FlowHarness(launchedBefore: false)
        try await harness.store.save(.sample)

        await harness.flow.start()

        #expect(harness.flow.route == .loggedOut)
        #expect(try await harness.store.refreshToken() == nil)
    }

    @Test func unlock_withAValidSession_showsTheApp() async throws {
        let harness = FlowHarness()
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(harness.flow.route == .ready)
    }

    @Test func unlock_whenTheSessionExpired_goesBackToSignIn() async throws {
        let harness = FlowHarness(refresh: FakeRefresh(result: .failure(.sessionExpired)))
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(harness.flow.route == .loggedOut)
        #expect(try await harness.store.refreshToken() == nil)
    }

    @Test func unlock_whenOffline_staysLockedAndSaysWhy() async throws {
        let harness = FlowHarness(refresh: FakeRefresh(result: .failure(.offline)))
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(harness.flow.route == .locked)
        #expect(harness.flow.unlockError == AppError.offline.feedback)
    }

    @Test func unlock_asksForFaceIDFirst() async throws {
        let biometrics = FakeBiometrics()
        let harness = FlowHarness(biometrics: biometrics)
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(await biometrics.prompts == 1)
        #expect(harness.flow.biometricKind == .faceID)
        #expect(harness.flow.route == .ready)
    }

    @Test(arguments: [BiometricOutcome.cancelled, .fallback])
    func unlock_whenFaceIDIsClosed_staysLockedQuietly(outcome: BiometricOutcome) async throws {
        let harness = FlowHarness(biometrics: FakeBiometrics(outcome: outcome))
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(harness.flow.route == .locked)
        #expect(harness.flow.unlockError == nil)
    }

    @Test func unlock_whenFaceIDFails_staysLockedAndSaysWhy() async throws {
        let harness = FlowHarness(biometrics: FakeBiometrics(outcome: .failed))
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(harness.flow.route == .locked)
        #expect(harness.flow.unlockError?.kind == .error)
    }

    @Test func unlock_withoutBiometrics_resumesWithoutAPrompt() async throws {
        let biometrics = FakeBiometrics(kind: .none, outcome: .failed)
        let harness = FlowHarness(biometrics: biometrics)
        try await harness.store.save(.sample)
        await harness.flow.start()

        await harness.flow.unlock()

        #expect(await biometrics.prompts == 0)
        #expect(harness.flow.route == .ready)
    }

    @Test func theLockedScreen_greetsWithTheSavedName() async throws {
        let harness = FlowHarness()
        try await harness.store.save(.sample)
        try await harness.store.saveProfile(UserProfile(displayName: "Alex Demo"))

        await harness.flow.start()

        #expect(harness.flow.profile?.firstName == "Alex")
    }

    @Test func afterSigningIn_theProfileIsFetchedAndKept() async throws {
        let harness = FlowHarness()
        try await harness.store.save(.sample)

        await harness.flow.refreshProfile()

        #expect(harness.flow.profile == UserProfile(displayName: "Alex Demo"))
        #expect(try await harness.store.profile() == UserProfile(displayName: "Alex Demo"))
    }

    @Test func whenTheProfileCannotBeRead_theGreetingHasNoName() async throws {
        let harness = FlowHarness(profiles: FakeProfiles(result: .failure(.offline)))
        try await harness.store.save(.sample)

        await harness.flow.refreshProfile()

        #expect(harness.flow.profile == nil)
    }

    @Test func signingIn_showsTheApp() async throws {
        let harness = FlowHarness()
        await harness.flow.start()
        harness.flow.showSignIn()
        let login = try #require(harness.flow.login)
        login.username = "alex.demo"
        login.password = "coinflip-demo"

        await login.submit()

        #expect(harness.flow.route == .ready)
        #expect(harness.flow.loggedOutPath.isEmpty)
        #expect(try await harness.store.refreshToken() == "refresh-1")
    }

    @Test func signOut_wipesTheTokensAndWhatWasTyped() async throws {
        let harness = FlowHarness()
        await harness.flow.start()
        harness.flow.showSignIn()
        harness.flow.login?.username = "alex.demo"
        try await harness.store.save(.sample)

        await harness.flow.signOut()

        #expect(harness.flow.route == .loggedOut)
        #expect(harness.flow.login == nil)
        #expect(await harness.store.accessToken() == nil)
        #expect(try await harness.store.refreshToken() == nil)
    }
}
