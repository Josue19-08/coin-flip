import Foundation
import LocalAuthentication
import Security

/// How reading the Face ID copy of the vault key ended (ADR-013).
public enum BiometricKeyRead: Equatable, Sendable {
    case key(Data)
    /// The user closed the prompt.
    case cancelled
    /// Not recognised or locked out.
    case failed
    /// The item is gone: a face was added or removed in Settings, or it was never saved.
    case invalidated
}

/// Keeps one secret that only the enrolled face can release. Tests use a fake.
public protocol BiometricKeyStore: Sendable {
    func save(_ key: Data) throws
    /// Shows the Face ID prompt with `reason`; the Secure Enclave releases the key only on a match.
    func read(reason: String) async -> BiometricKeyRead
    func remove() throws
}

/// The Keychain item behind `.biometryCurrentSet`: no Bool decides, the key itself is released.
public struct KeychainBiometricKeyStore: BiometricKeyStore {
    private let service: String
    private static let account = "vault.key.biometric"

    public init(service: String = "app.coinflip") {
        self.service = service
    }

    public func save(_ key: Data) throws {
        try remove()
        var error: Unmanaged<CFError>?
        guard
            let access = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                .biometryCurrentSet,  // only the faces enrolled now; a new face invalidates it
                &error
            )
        else { throw SecretStoreError.keychain(status: errSecParam) }
        var query = baseQuery
        query[kSecValueData as String] = key
        query[kSecAttrAccessControl as String] = access
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw SecretStoreError.keychain(status: status) }
    }

    public func read(reason: String) async -> BiometricKeyRead {
        let query = baseQuery
        // SecItemCopyMatching waits while the prompt is up, so it runs off the main thread.
        return await Task.detached {
            let context = LAContext()
            context.localizedReason = reason
            context.localizedFallbackTitle = ""  // the app offers its own PIN afterwards
            var request = query
            request[kSecReturnData as String] = true
            request[kSecMatchLimit as String] = kSecMatchLimitOne
            request[kSecUseAuthenticationContext as String] = context
            var result: AnyObject?
            let status = SecItemCopyMatching(request as CFDictionary, &result)
            return Self.outcome(status: status, data: result as? Data)
        }.value
    }

    public func remove() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SecretStoreError.keychain(status: status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: Self.account,
        ]
    }

    static func outcome(status: OSStatus, data: Data?) -> BiometricKeyRead {
        switch status {
        case errSecSuccess: data.map(BiometricKeyRead.key) ?? .invalidated
        case errSecUserCanceled: .cancelled
        case errSecItemNotFound: .invalidated
        default: .failed
        }
    }
}
