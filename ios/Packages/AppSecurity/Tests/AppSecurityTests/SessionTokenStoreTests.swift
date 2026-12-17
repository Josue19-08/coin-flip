import Core
import CryptoKit
import Foundation
import Testing

@testable import AppSecurity

/// The session vault (ADR-013): token sealed to a key pair whose private key Face ID and the PIN keep.
struct SessionTokenStoreTests {
    typealias Face = InMemoryBiometricKeyStore.Face

    private let tokens = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)
    private let refreshed = AuthTokens(accessToken: "access-2", refreshToken: "refresh-2", accessTokenLifetime: 900)
    private let secrets = InMemorySecretStore()
    private let faceID = InMemoryBiometricKeyStore()

    private func makeStore() -> SessionTokenStore {
        SessionTokenStore(secrets: secrets, biometricKeys: faceID)
    }

    @Test func aSignIn_opensASessionInMemory() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")

        #expect(await store.accessToken() == "access-1")
        #expect(try await store.refreshToken() == "refresh-1")
        #expect(await store.isUnlocked)
    }

    @Test func theRefreshTokenIsNeverStoredReadable() async throws {
        try await makeStore().startSession(tokens, username: "alex.demo")

        let sealed = try #require(try secrets.value(for: SessionTokenStore.sealedTokenKey))
        #expect(sealed.range(of: Data("refresh-1".utf8)) == nil)
        #expect(faceID.hasKey)
    }

    @Test func afterRelaunch_theVaultIsLockedUntilFaceID() async throws {
        try await makeStore().startSession(tokens, username: "alex.demo")
        let relaunched = makeStore()

        #expect(try await relaunched.hasSession())
        #expect(await relaunched.accessToken() == nil)
        await #expect(throws: VaultError.locked) { try await relaunched.refreshToken() }

        #expect(await relaunched.unlockWithBiometrics(reason: "Unlock") == .unlocked)
        #expect(try await relaunched.refreshToken() == "refresh-1")
    }

    @Test(arguments: [(Face.cancel, VaultUnlock.cancelled), (Face.noMatch, VaultUnlock.failed)])
    func faceIDThatDoesNotMatch_leavesTheVaultLocked(face: Face, expected: VaultUnlock) async throws {
        try await makeStore().startSession(tokens, username: "alex.demo")
        let relaunched = makeStore()
        faceID.setFace(face)

        #expect(await relaunched.unlockWithBiometrics(reason: "Unlock") == expected)
        await #expect(throws: VaultError.locked) { try await relaunched.refreshToken() }
    }

    @Test func aNewFaceInSettings_invalidatesTheVault() async throws {
        try await makeStore().startSession(tokens, username: "alex.demo")
        faceID.enrollNewFace()

        #expect(await makeStore().unlockWithBiometrics(reason: "Unlock") == .invalidated)
    }

    @Test func thePinCopyOfTheKey_opensTheVault() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")
        let key = try #require(await store.currentKey())

        let relaunched = makeStore()
        try await relaunched.unlock(withKey: key)

        #expect(try await relaunched.refreshToken() == "refresh-1")
    }

    @Test func aWrongKey_doesNotOpenTheVault() async throws {
        try await makeStore().startSession(tokens, username: "alex.demo")
        let stranger = Curve25519.KeyAgreement.PrivateKey().rawRepresentation

        await #expect(throws: (any Error).self) { try await makeStore().unlock(withKey: stranger) }
    }

    @Test func aRefresh_resealsWithoutAskingForTheFace() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")

        try await store.save(refreshed)

        #expect(faceID.reads == 0)
        #expect(try await store.refreshToken() == "refresh-2")
        let relaunched = makeStore()
        #expect(await relaunched.unlockWithBiometrics(reason: "Unlock") == .unlocked)
        #expect(try await relaunched.refreshToken() == "refresh-2")
    }

    @Test func thePasswordForTheRememberedAccount_keepsFaceIDAndThePin() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")
        let pinCopy = try #require(await store.currentKey())
        await store.lock()

        try await store.startSession(refreshed, username: "alex.demo")

        #expect(await store.lastSignInKeptKeys)
        #expect(faceID.reads == 0)
        let byFace = makeStore()
        #expect(await byFace.unlockWithBiometrics(reason: "Unlock") == .unlocked)
        #expect(try await byFace.refreshToken() == "refresh-2")
        let byPin = makeStore()
        try await byPin.unlock(withKey: pinCopy)
        #expect(try await byPin.refreshToken() == "refresh-2")
    }

    @Test func anotherAccount_startsANewVault() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")
        let alexKey = try #require(await store.currentKey())
        try await store.saveProfile(UserProfile(displayName: "Alex Demo"))
        await store.lock()

        try await store.startSession(refreshed, username: "sam.demo")

        #expect(await !store.lastSignInKeptKeys)
        #expect(try await store.profile() == nil)
        await #expect(throws: (any Error).self) { try await makeStore().unlock(withKey: alexKey) }
    }

    @Test func lock_forgetsMemoryButKeepsTheAccountRemembered() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")
        try await store.saveProfile(UserProfile(displayName: "Alex Demo"))

        await store.lock()

        #expect(await store.accessToken() == nil)
        #expect(await store.currentKey() == nil)
        #expect(try await store.hasSession())
        #expect(try await store.profile() == UserProfile(displayName: "Alex Demo"))
    }

    @Test func clear_forgetsEverything() async throws {
        let store = makeStore()
        try await store.startSession(tokens, username: "alex.demo")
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

    @Test func aSignInWhenTheDeviceRefuses_throwsAndKeepsNoAccessToken() async throws {
        let store = SessionTokenStore(secrets: RefusingSecretStore(), biometricKeys: faceID)

        await #expect(throws: SecretStoreError.self) {
            try await store.startSession(tokens, username: "alex.demo")
        }
        #expect(await store.accessToken() == nil)
    }
}

private struct RefusingSecretStore: SecretStore {
    func set(_ value: Data, for key: String) throws { throw SecretStoreError.keychain(status: -25293) }
    func value(for key: String) throws -> Data? { nil }
    func remove(_ key: String) throws {}
}
