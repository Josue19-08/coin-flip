import Core
import CryptoKit
import Foundation

/// Where the session tokens live while the app runs and between launches.
public protocol TokenStore: Sendable {
    /// Keeps the tokens: the refresh token sealed on the device, the access token only in memory.
    func save(_ tokens: AuthTokens) async throws
    /// The access token, or `nil` after a relaunch, a lock or a sign-out.
    func accessToken() async -> String?
    /// `nil` when there is no saved session. Throws `VaultError.locked` while the vault is locked.
    func refreshToken() async throws -> String?
    /// Keeps who is signed in, so the sign-in screen can greet them without asking the server.
    func saveProfile(_ profile: UserProfile) async throws
    func profile() async throws -> UserProfile?
    /// Forgets everything: sealed token, both key copies and the profile ("Forget this iPhone").
    func clear() async throws
}

public enum VaultError: Error, Equatable, Sendable {
    /// The saved session exists but has not been opened with Face ID or the PIN yet.
    case locked
}

/// How opening the vault with Face ID ended.
public enum VaultUnlock: Equatable, Sendable {
    case unlocked
    case cancelled
    case failed
    /// The Face ID copy of the key is gone (a face was enrolled): the vault cannot be opened.
    case invalidated
}

/// The app's session vault (ADR-013).
///
/// The refresh token is sealed with AES-GCM under a random vault key. That key is kept twice:
/// behind Face ID (`BiometricKeyStore`) and wrapped with the PIN (`PinStore`). Opening the vault
/// puts the key in memory for the session, so refreshing the token never asks for the face again.
/// `lock()` forgets the key and the access token but keeps the vault: the account stays remembered.
public actor SessionTokenStore: TokenStore {
    static let sealedTokenKey = "vault.token"
    static let displayNameKey = "profile.displayName"

    private let secrets: any SecretStore
    private let biometricKeys: any BiometricKeyStore
    private var vaultKey: SymmetricKey?
    private var currentAccessToken: String?

    public init(secrets: any SecretStore = KeychainSecretStore(), biometricKeys: any BiometricKeyStore) {
        self.secrets = secrets
        self.biometricKeys = biometricKeys
    }

    // MARK: Vault

    /// `true` when a session is saved on this device, open or not.
    public func hasSession() throws -> Bool {
        try secrets.value(for: Self.sealedTokenKey) != nil
    }

    public var isUnlocked: Bool { vaultKey != nil }

    /// The vault key while open, for wrapping it with a new PIN.
    public func currentKey() -> Data? {
        vaultKey.map { $0.withUnsafeBytes { Data($0) } }
    }

    /// Asks for Face ID by reading the key's biometric copy. Nothing is decided by a Bool.
    public func unlockWithBiometrics(reason: String) async -> VaultUnlock {
        switch await biometricKeys.read(reason: reason) {
        case .key(let data):
            return (try? unlock(withKey: data)) == nil ? .invalidated : .unlocked
        case .cancelled: return .cancelled
        case .failed: return .failed
        case .invalidated: return .invalidated
        }
    }

    /// Opens the vault with a key from the PIN copy. Throws if it does not open the sealed token.
    public func unlock(withKey data: Data) throws {
        let key = SymmetricKey(data: data)
        guard let sealed = try secrets.value(for: Self.sealedTokenKey) else { throw VaultError.locked }
        _ = try AES.GCM.open(AES.GCM.SealedBox(combined: sealed), using: key)
        vaultKey = key
    }

    /// Step-up confirmation (E2-06): Face ID must release the key again. The vault stays as it is.
    public func confirmWithBiometrics(reason: String) async -> BiometricKeyRead {
        await biometricKeys.read(reason: reason)
    }

    /// Sign-out and auto-lock: forget the key and the access token, keep the vault.
    public func lock() {
        vaultKey = nil
        currentAccessToken = nil
    }

    // MARK: TokenStore

    /// While open, reseals the new refresh token with the same key. While locked (a password
    /// sign-in), starts a new vault: a new key, saved behind Face ID, replaces the old one.
    public func save(_ tokens: AuthTokens) throws {
        let key: SymmetricKey
        if let vaultKey {
            key = vaultKey
        } else {
            key = SymmetricKey(size: .bits256)
            try biometricKeys.save(key.withUnsafeBytes { Data($0) })
        }
        let sealed = try AES.GCM.seal(Data(tokens.refreshToken.utf8), using: key)
        guard let combined = sealed.combined else { throw VaultError.locked }
        try secrets.set(combined, for: Self.sealedTokenKey)
        vaultKey = key
        currentAccessToken = tokens.accessToken
    }

    public func accessToken() -> String? {
        currentAccessToken
    }

    public func refreshToken() throws -> String? {
        guard let sealed = try secrets.value(for: Self.sealedTokenKey) else { return nil }
        guard let vaultKey else { throw VaultError.locked }
        let data = try AES.GCM.open(AES.GCM.SealedBox(combined: sealed), using: vaultKey)
        return String(bytes: data, encoding: .utf8)
    }

    public func clear() throws {
        lock()
        try secrets.remove(Self.sealedTokenKey)
        try secrets.remove(Self.displayNameKey)
        try biometricKeys.remove()
    }

    public func saveProfile(_ profile: UserProfile) throws {
        try secrets.set(Data(profile.displayName.utf8), for: Self.displayNameKey)
    }

    public func profile() throws -> UserProfile? {
        try secrets.value(for: Self.displayNameKey)
            .flatMap { String(bytes: $0, encoding: .utf8) }
            .map(UserProfile.init(displayName:))
    }
}

/// Lets the sign-in use case keep the session without knowing about the Keychain.
extension SessionTokenStore: SessionStore {}
