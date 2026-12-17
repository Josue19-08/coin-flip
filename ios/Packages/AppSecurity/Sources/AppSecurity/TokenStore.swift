import Core
import CryptoKit
import Foundation

/// Where the session tokens live while the app runs and between launches.
public protocol TokenStore: Sendable {
    /// Keeps refreshed tokens: the refresh token sealed on the device, the access token in memory.
    func save(_ tokens: AuthTokens) async throws
    /// The access token, or `nil` after a relaunch, a lock or a sign-out.
    func accessToken() async -> String?
    /// `nil` when there is no saved session. Throws `VaultError.locked` while the vault is locked.
    func refreshToken() async throws -> String?
    /// Keeps who is signed in, so the sign-in screen can greet them without asking the server.
    func saveProfile(_ profile: UserProfile) async throws
    func profile() async throws -> UserProfile?
    /// Forgets everything: sealed token, keys, username and profile ("Forget this iPhone").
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
/// The refresh token is sealed with HPKE to a Curve25519 key pair. The **public** key only seals,
/// so it is stored openly; the **private** key is the only one that opens, and it is kept twice:
/// behind Face ID (`BiometricKeyStore`) and wrapped with the PIN (`PinStore`).
///
/// Because sealing needs only the public key, a password sign-in to the remembered account seals
/// its new session without Face ID or the PIN, and both keep working. Another account gets a new
/// key pair. While a session is open its tokens live in memory, so refreshes never prompt.
public actor SessionTokenStore: TokenStore {
    static let sealedTokenKey = "vault.token"
    static let publicKeyKey = "vault.publicKey"
    static let usernameKey = "vault.username"
    static let displayNameKey = "profile.displayName"
    private static let ciphersuite = HPKE.Ciphersuite.Curve25519_SHA256_ChachaPoly
    private static let info = Data("coinflip.vault.v1".utf8)

    private let secrets: any SecretStore
    private let biometricKeys: any BiometricKeyStore
    private var privateKey: Curve25519.KeyAgreement.PrivateKey?
    private var currentRefreshToken: String?
    private var currentAccessToken: String?
    /// `true` when the last password sign-in was the remembered account: Face ID and the PIN
    /// still open the vault, so no new PIN is needed.
    public private(set) var lastSignInKeptKeys = false

    public init(secrets: any SecretStore = KeychainSecretStore(), biometricKeys: any BiometricKeyStore) {
        self.secrets = secrets
        self.biometricKeys = biometricKeys
    }

    // MARK: Vault

    /// `true` when a session is saved on this device, open or not.
    public func hasSession() throws -> Bool {
        try secrets.value(for: Self.sealedTokenKey) != nil
    }

    /// `true` while a session is open in memory.
    public var isUnlocked: Bool { currentRefreshToken != nil }

    /// The private key while it is in memory, for wrapping it with a new PIN.
    public func currentKey() -> Data? {
        privateKey?.rawRepresentation
    }

    /// Asks for Face ID by reading the private key's biometric copy. Nothing is decided by a Bool.
    public func unlockWithBiometrics(reason: String) async -> VaultUnlock {
        switch await biometricKeys.read(reason: reason) {
        case .key(let data):
            return (try? unlock(withKey: data)) == nil ? .invalidated : .unlocked
        case .cancelled: return .cancelled
        case .failed: return .failed
        case .invalidated: return .invalidated
        }
    }

    /// Opens the vault with the private key (from the PIN copy). Throws if it does not open it.
    public func unlock(withKey data: Data) throws {
        let key = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: data)
        guard let sealed = try secrets.value(for: Self.sealedTokenKey) else { throw VaultError.locked }
        currentRefreshToken = try Self.open(sealed, with: key)
        privateKey = key
    }

    /// Step-up confirmation (E2-06): Face ID must release the key again. The vault stays as it is.
    public func confirmWithBiometrics(reason: String) async -> BiometricKeyRead {
        await biometricKeys.read(reason: reason)
    }

    /// Sign-out and auto-lock: forget what is in memory, keep the vault for Face ID and the PIN.
    public func lock() {
        privateKey = nil
        currentRefreshToken = nil
        currentAccessToken = nil
    }

    /// A password sign-in. The remembered account keeps its keys; anyone else starts a new vault.
    public func startSession(_ tokens: AuthTokens, username: String) throws {
        let remembered = try secrets.value(for: Self.usernameKey).flatMap { String(bytes: $0, encoding: .utf8) }
        let publicKey: Curve25519.KeyAgreement.PublicKey
        if remembered == username, let stored = try storedPublicKey() {
            publicKey = stored
            lastSignInKeptKeys = true
        } else {
            let newKey = Curve25519.KeyAgreement.PrivateKey()
            try biometricKeys.save(newKey.rawRepresentation)
            try secrets.set(newKey.publicKey.rawRepresentation, for: Self.publicKeyKey)
            try secrets.set(Data(username.utf8), for: Self.usernameKey)
            try secrets.remove(Self.displayNameKey)
            privateKey = newKey
            publicKey = newKey.publicKey
            lastSignInKeptKeys = false
        }
        try seal(tokens, to: publicKey)
    }

    // MARK: TokenStore

    /// A refresh during an open session: reseals the new refresh token. Needs no prompt.
    public func save(_ tokens: AuthTokens) throws {
        guard let publicKey = try storedPublicKey() else { throw VaultError.locked }
        try seal(tokens, to: publicKey)
    }

    public func accessToken() -> String? {
        currentAccessToken
    }

    public func refreshToken() throws -> String? {
        if let currentRefreshToken { return currentRefreshToken }
        guard try hasSession() else { return nil }
        throw VaultError.locked
    }

    public func clear() throws {
        lock()
        lastSignInKeptKeys = false
        for key in [Self.sealedTokenKey, Self.publicKeyKey, Self.usernameKey, Self.displayNameKey] {
            try secrets.remove(key)
        }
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

    // MARK: Sealing

    private func storedPublicKey() throws -> Curve25519.KeyAgreement.PublicKey? {
        try secrets.value(for: Self.publicKeyKey).map { try Curve25519.KeyAgreement.PublicKey(rawRepresentation: $0) }
    }

    private func seal(_ tokens: AuthTokens, to publicKey: Curve25519.KeyAgreement.PublicKey) throws {
        var sender = try HPKE.Sender(recipientKey: publicKey, ciphersuite: Self.ciphersuite, info: Self.info)
        let ciphertext = try sender.seal(Data(tokens.refreshToken.utf8))
        let box = SealedToken(encapsulatedKey: sender.encapsulatedKey, ciphertext: ciphertext)
        try secrets.set(JSONEncoder().encode(box), for: Self.sealedTokenKey)
        currentRefreshToken = tokens.refreshToken
        currentAccessToken = tokens.accessToken
    }

    private static func open(_ sealed: Data, with key: Curve25519.KeyAgreement.PrivateKey) throws -> String {
        let box = try JSONDecoder().decode(SealedToken.self, from: sealed)
        var recipient = try HPKE.Recipient(
            privateKey: key, ciphersuite: ciphersuite, info: info, encapsulatedKey: box.encapsulatedKey
        )
        let data = try recipient.open(box.ciphertext)
        guard let token = String(bytes: data, encoding: .utf8) else { throw VaultError.locked }
        return token
    }
}

/// What the Keychain holds for the session: the HPKE encapsulated key and the sealed token.
struct SealedToken: Codable {
    let encapsulatedKey: Data
    let ciphertext: Data
}

/// Lets the sign-in use case keep the session without knowing about the Keychain.
extension SessionTokenStore: SessionStore {}
