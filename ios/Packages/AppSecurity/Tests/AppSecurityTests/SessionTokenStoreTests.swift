import Core
import Foundation
import Testing

@testable import AppSecurity

struct SessionTokenStoreTests {
    private let tokens = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)

    @Test func save_makesBothTokensAvailable() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore())

        try await store.save(tokens)

        #expect(await store.accessToken() == "access-1")
        #expect(try await store.refreshToken() == "refresh-1")
    }

    @Test func save_keepsOnlyTheRefreshTokenOnTheDevice() async throws {
        let secrets = InMemorySecretStore()
        let store = SessionTokenStore(secrets: secrets)

        try await store.save(tokens)

        #expect(secrets.keys == ["refreshToken"])
        let stored = try secrets.value(for: "refreshToken").flatMap { String(data: $0, encoding: .utf8) }
        #expect(stored == "refresh-1")
    }

    @Test func afterRelaunch_refreshTokenSurvivesButAccessTokenDoesNot() async throws {
        let secrets = InMemorySecretStore()
        try await SessionTokenStore(secrets: secrets).save(tokens)

        let relaunched = SessionTokenStore(secrets: secrets)

        #expect(await relaunched.accessToken() == nil)
        #expect(try await relaunched.refreshToken() == "refresh-1")
    }

    @Test func save_replacesThePreviousTokens() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore())
        try await store.save(tokens)

        try await store.save(AuthTokens(accessToken: "access-2", refreshToken: "refresh-2", accessTokenLifetime: 900))

        #expect(await store.accessToken() == "access-2")
        #expect(try await store.refreshToken() == "refresh-2")
    }

    @Test func clear_forgetsBothTokens() async throws {
        let secrets = InMemorySecretStore()
        let store = SessionTokenStore(secrets: secrets)
        try await store.save(tokens)

        try await store.clear()

        #expect(await store.accessToken() == nil)
        #expect(try await store.refreshToken() == nil)
        #expect(secrets.keys.isEmpty)
    }

    @Test func theProfileSurvivesARelaunchAndIsClearedWithTheSession() async throws {
        let secrets = InMemorySecretStore()
        try await SessionTokenStore(secrets: secrets).saveProfile(UserProfile(displayName: "Alex Demo"))

        let relaunched = SessionTokenStore(secrets: secrets)
        #expect(try await relaunched.profile() == UserProfile(displayName: "Alex Demo"))

        try await relaunched.clear()
        #expect(try await relaunched.profile() == nil)
        #expect(secrets.keys.isEmpty)
    }

    @Test func emptyStore_hasNoTokens() async throws {
        let store = SessionTokenStore(secrets: InMemorySecretStore())

        #expect(await store.accessToken() == nil)
        #expect(try await store.refreshToken() == nil)
    }

    @Test func save_whenTheDeviceRefuses_throwsAndKeepsNoAccessToken() async throws {
        let store = SessionTokenStore(secrets: RefusingSecretStore())

        await #expect(throws: SecretStoreError.keychain(status: -25293)) {
            try await store.save(tokens)
        }
        #expect(await store.accessToken() == nil)
    }
}

private struct RefusingSecretStore: SecretStore {
    func set(_ value: Data, for key: String) throws { throw SecretStoreError.keychain(status: -25293) }
    func value(for key: String) throws -> Data? { nil }
    func remove(_ key: String) throws {}
}
