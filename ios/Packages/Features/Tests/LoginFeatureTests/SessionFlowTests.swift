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
