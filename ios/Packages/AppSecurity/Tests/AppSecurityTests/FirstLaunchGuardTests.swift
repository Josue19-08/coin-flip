import Core
import Foundation
import Testing

@testable import AppSecurity

struct FirstLaunchGuardTests {
    private let tokens = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)

    /// A new `UserDefaults` suite per test, like a new install.
    private let suite = "FirstLaunchGuardTests.\(UUID().uuidString)"

    @Test func firstLaunch_removesATokenLeftByAnEarlierInstall() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore())
        try await store.startSession(tokens, username: "alex.demo")

        try await FirstLaunchGuard(store: store, suiteName: suite).clearLeftoversIfFirstLaunch()

        #expect(try await store.refreshToken() == nil)
    }

    @Test func firstLaunch_removesAPinLeftByAnEarlierInstall() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore())
        let pins = PinStore(secrets: InMemorySecretStore(), iterations: 1_000)
        try await pins.create("408215")

        try await FirstLaunchGuard(store: store, pins: pins, suiteName: suite).clearLeftoversIfFirstLaunch()

        #expect(try await !pins.hasPin())
    }

    @Test func laterLaunches_keepTheSession() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore())
        let launchGuard = FirstLaunchGuard(store: store, suiteName: suite)
        try await launchGuard.clearLeftoversIfFirstLaunch()
        try await store.startSession(tokens, username: "alex.demo")

        try await launchGuard.clearLeftoversIfFirstLaunch()

        #expect(try await store.refreshToken() == "refresh-1")
    }
}
