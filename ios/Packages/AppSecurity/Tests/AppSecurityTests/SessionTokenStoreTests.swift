import Core
import Foundation
import Testing

@testable import AppSecurity

/// The session vault (ADR-013): sealed refresh token, Face ID and PIN copies of the key.
struct SessionTokenStoreTests {
    private let tokens = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)
    private let secrets = InMemorySecretStore()
    private let faceID = InMemoryBiometricKeyStore()

    private func makeStore() -> SessionTokenStore {
        SessionTokenStore(secrets: secrets, biometricKeys: faceID)
    }

    @Test func save_makesBothTokensAvailableWhileOpen() async throws {
        let store = makeStore()
        try await store.save(tokens)

        #expect(await store.accessToken() == "access-1")
        #expect(try await store.refreshToken() == "refresh-1")
        #expect(await store.isUnlocked)
    }

    @Test func theRefreshTokenIsNeverStoredReadable() async throws {
        try await makeStore().save(tokens)

        let sealed = try #require(try secrets.value(for: SessionTokenStore.sealedTokenKey))
        #expect(sealed.range(of: Data("refresh-1".utf8)) == nil)
        #expect(secrets.keys == [SessionTokenStore.sealedTokenKey])
        #expect(faceID.hasKey)
    }

    @Test func afterRelaunch_theVaultIsLockedUntilFaceID() async throws {
        try await makeStore().save(tokens)
        let relaunched = makeStore()

        #expect(try await relaunched.hasSession())
        #expect(await relaunched.accessToken() == nil)
        await #expect(throws: VaultError.locked) { try await relaunched.refreshToken() }

        #expect(await relaunched.unlockWithBiometrics(reason: "Unlock") == .unlocked)
        #expect(try await relaunched.refreshToken() == "refresh-1")
    }

    typealias Face = InMemoryBiometricKeyStore.Face

    @Test(arguments: [(Face.cancel, VaultUnlock.cancelled), (Face.noMatch, VaultUnlock.failed)])
    func faceIDThatDoesNotMatch_leavesTheVaultLocked(face: Face, expected: VaultUnlock) async throws {
        try await makeStore().save(tokens)
        let relaunched = makeStore()
        faceID.setFace(face)

        #expect(await relaunched.unlockWithBiometrics(reason: "Unlock") == expected)
        await #expect(throws: VaultError.locked) { try await relaunched.refreshToken() }
    }

    @Test func aNewFaceInSettings_invalidatesTheVault() async throws {
        try await makeStore().save(tokens)
        faceID.enrollNewFace()

        #expect(await makeStore().unlockWithBiometrics(reason: "Unlock") == .invalidated)
    }

    @Test func thePinCopyOfTheKey_opensTheVault() async throws {
        let store = makeStore()
        try await store.save(tokens)
        let key = try #require(await store.currentKey())
        let relaunched = makeStore()

        try await relaunched.unlock(withKey: key)

        #expect(try await relaunched.refreshToken() == "refresh-1")
    }

    @Test func aWrongKey_doesNotOpenTheVault() async throws {
        try await makeStore().save(tokens)

        await #expect(throws: (any Error).self) { try await makeStore().unlock(withKey: Data(repeating: 7, count: 32)) }
    }

    @Test func aRefreshWhileOpen_keepsTheSameKey() async throws {
        let store = makeStore()
        try await store.save(tokens)
        let key = await store.currentKey()

        try await store.save(AuthTokens(accessToken: "access-2", refreshToken: "refresh-2", accessTokenLifetime: 900))

        #expect(await store.currentKey() == key)
        #expect(faceID.reads == 0)
        #expect(try await store.refreshToken() == "refresh-2")
    }

    @Test func aPasswordSignInWhileLocked_startsANewVault() async throws {
        let store = makeStore()
        try await store.save(tokens)
        let oldKey = await store.currentKey()
        await store.lock()

        try await store.save(AuthTokens(accessToken: "access-9", refreshToken: "refresh-9", accessTokenLifetime: 900))

        #expect(await store.currentKey() != oldKey)
        #expect(try await store.refreshToken() == "refresh-9")
    }

    @Test func lock_forgetsTheKeyButKeepsTheAccountRemembered() async throws {
        let store = makeStore()
        try await store.save(tokens)
        try await store.saveProfile(UserProfile(displayName: "Alex Demo"))

        await store.lock()

        #expect(await store.accessToken() == nil)
        #expect(await store.currentKey() == nil)
        #expect(try await store.hasSession())
        #expect(try await store.profile() == UserProfile(displayName: "Alex Demo"))
    }

    @Test func clear_forgetsEverything() async throws {
        let store = makeStore()
        try await store.save(tokens)
        try await store.saveProfile(UserProfile(displayName: "Alex Demo"))

        try await store.clear()

        #expect(try await !store.hasSession())
        #expect(try await store.profile() == nil)
        #expect(secrets.keys.isEmpty)
        #expect(!faceID.hasKey)
    }

    @Test func emptyStore_hasNoSession() async throws {
        let store = makeStore()
        #expect(try await !store.hasSession())
        #expect(try await store.refreshToken() == nil)
    }

    @Test func save_whenTheDeviceRefuses_throwsAndKeepsNoAccessToken() async throws {
        let store = SessionTokenStore(secrets: RefusingSecretStore(), biometricKeys: faceID)

        await #expect(throws: SecretStoreError.self) { try await store.save(tokens) }
        #expect(await store.accessToken() == nil)
    }
}

private struct RefusingSecretStore: SecretStore {
    func set(_ value: Data, for key: String) throws { throw SecretStoreError.keychain(status: -25293) }
    func value(for key: String) throws -> Data? { nil }
    func remove(_ key: String) throws {}
}
