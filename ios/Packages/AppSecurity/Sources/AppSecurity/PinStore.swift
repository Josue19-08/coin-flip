import CommonCrypto
import CryptoKit
import Foundation
import Security

/// The result of checking a PIN.
public enum PinCheck: Equatable, Sendable {
    case correct
    case wrong(attemptsLeft: Int)
    /// The last attempt failed: the PIN is gone and the caller must end the session.
    case lockedOut
}

public enum PinError: Error, Equatable, Sendable {
    /// Not exactly `PinStore.length` digits.
    case invalidFormat
    /// All digits equal or a straight sequence, such as `111111` or `123456`.
    case tooSimple
    /// No PIN has been created yet.
    case notSet
}

/// Creates, checks and removes the app PIN (ADR-011).
///
/// The PIN is never stored: only a random salt and a PBKDF2-HMAC-SHA256 hash, in the Keychain.
/// Failed attempts are counted in the Keychain too, so closing the app does not reset them.
public actor PinStore {
    public static let length = 6
    public static let maxAttempts = 3

    static let pinKey = "pin.v1"
    static let failuresKey = "pin.failures"

    private let secrets: any SecretStore
    private let iterations: UInt32

    /// `iterations` is lowered only by tests; the app keeps the default (ADR-011).
    public init(secrets: any SecretStore = KeychainSecretStore(), iterations: UInt32 = 210_000) {
        self.secrets = secrets
        self.iterations = iterations
    }

    public func hasPin() throws -> Bool {
        try secrets.value(for: Self.pinKey) != nil
    }

    /// Checks the format and saves a new PIN, resetting the failure count.
    /// Checks the format and saves a new PIN, resetting the failure count. With `key`, also keeps
    /// the vault key sealed under a key derived from the PIN, so the PIN can open the vault (ADR-013).
    public func create(_ pin: String, protecting key: Data? = nil) throws {
        try Self.validate(pin)
        let salt = try Self.randomSalt()
        var wrapSalt: Data?
        var wrappedKey: Data?
        if let key {
            let newWrapSalt = try Self.randomSalt()
            let sealed = try AES.GCM.seal(key, using: Self.wrappingKey(pin, salt: newWrapSalt, iterations: iterations))
            wrapSalt = newWrapSalt
            wrappedKey = sealed.combined
        }
        let stored = StoredPin(
            salt: salt, hash: Self.hash(pin, salt: salt, iterations: iterations), iterations: iterations,
            wrapSalt: wrapSalt, wrappedKey: wrappedKey
        )
        try secrets.set(JSONEncoder().encode(stored), for: Self.pinKey)
        try secrets.remove(Self.failuresKey)
    }

    /// The vault key kept with the PIN, once `verify` said the PIN is correct. `nil` when this PIN
    /// keeps no key (created before ADR-013).
    public func vaultKey(unlockedBy pin: String) throws -> Data? {
        guard let data = try secrets.value(for: Self.pinKey) else { throw PinError.notSet }
        let stored = try JSONDecoder().decode(StoredPin.self, from: data)
        guard let wrapSalt = stored.wrapSalt, let wrappedKey = stored.wrappedKey else { return nil }
        let key = Self.wrappingKey(pin, salt: wrapSalt, iterations: stored.iterations)
        return try AES.GCM.open(AES.GCM.SealedBox(combined: wrappedKey), using: key)
    }

    public func verify(_ pin: String) throws -> PinCheck {
        guard let data = try secrets.value(for: Self.pinKey) else { throw PinError.notSet }
        let stored = try JSONDecoder().decode(StoredPin.self, from: data)
        let candidate = Self.hash(pin, salt: stored.salt, iterations: stored.iterations)
        if Self.constantTimeEquals(candidate, stored.hash) {
            try secrets.remove(Self.failuresKey)
            return .correct
        }
        let failures = try failureCount() + 1
        if failures >= Self.maxAttempts {
            try remove()
            return .lockedOut
        }
        try secrets.set(Data(String(failures).utf8), for: Self.failuresKey)
        return .wrong(attemptsLeft: Self.maxAttempts - failures)
    }

    /// Forgets the PIN and its failure count (sign-out, lockout, reinstall).
    public func remove() throws {
        try secrets.remove(Self.pinKey)
        try secrets.remove(Self.failuresKey)
    }

    private func failureCount() throws -> Int {
        let data = try secrets.value(for: Self.failuresKey)
        return data.flatMap { String(bytes: $0, encoding: .utf8) }.flatMap { Int($0) } ?? 0
    }

    // MARK: Rules and crypto

    /// Throws `PinError.invalidFormat` or `.tooSimple`; lets a screen check before saving.
    public static func validate(_ pin: String) throws {
        let digits = pin.compactMap(\.wholeNumberValue)
        guard pin.count == length, digits.count == length, pin.allSatisfy(\.isASCII) else {
            throw PinError.invalidFormat
        }
        let steps = Set(zip(digits, digits.dropFirst()).map { $1 - $0 })
        // One repeated step of 0 (111111), +1 (123456) or -1 (654321) is too easy to guess.
        if steps.count == 1, let step = steps.first, abs(step) <= 1 {
            throw PinError.tooSimple
        }
    }

    private static func randomSalt() throws -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else { throw SecretStoreError.keychain(status: status) }
        return Data(bytes)
    }

    /// PBKDF2-HMAC-SHA256: the hash is repeated `iterations` times so each guess costs time.
    static func hash(_ pin: String, salt: Data, iterations: UInt32) -> Data {
        let password = Array(pin.utf8)
        let saltBytes = Array(salt)
        var derived = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        password.withUnsafeBufferPointer { passwordBuffer in
            passwordBuffer.withMemoryRebound(to: CChar.self) { passwordChars in
                _ = CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passwordChars.baseAddress, passwordChars.count,
                    saltBytes, saltBytes.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    iterations,
                    &derived, derived.count
                )
            }
        }
        return Data(derived)
    }

    /// A separate salt from the hash's, so the stored hash never doubles as the wrapping key.
    private static func wrappingKey(_ pin: String, salt: Data, iterations: UInt32) -> SymmetricKey {
        SymmetricKey(data: hash(pin, salt: salt, iterations: iterations))
    }

    /// Looks at every byte whatever happens, so the time taken does not tell how much matched.
    static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        return zip(lhs, rhs).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }
}

/// What the Keychain holds for the PIN. Never the PIN itself.
struct StoredPin: Codable {
    let salt: Data
    let hash: Data
    let iterations: UInt32
    /// The vault key sealed under a PIN-derived key, and that key's own salt (ADR-013).
    var wrapSalt: Data?
    var wrappedKey: Data?
}
