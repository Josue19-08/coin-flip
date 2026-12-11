import Foundation
import Security

/// Keeps secrets in the iOS Keychain.
///
/// Items are readable only while the device is unlocked, only if it has a passcode, and never leave
/// the device (no iCloud, no backups). The Keychain needs an app identity, so its tests live in the
/// app's test target, not in this package's.
public struct KeychainSecretStore: SecretStore {
    private let service: String

    /// `service` groups this app's items. Tests pass their own so they never touch real data.
    public init(service: String = "app.coinflip") {
        self.service = service
    }

    public func set(_ value: Data, for key: String) throws {
        try remove(key)
        var query = baseQuery(for: key)
        query[kSecValueData as String] = value
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        try check(SecItemAdd(query as CFDictionary, nil))
    }

    public func value(for key: String) throws -> Data? {
        var query = baseQuery(for: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return result as? Data
    }

    public func remove(_ key: String) throws {
        let status = SecItemDelete(baseQuery(for: key) as CFDictionary)
        if status == errSecItemNotFound { return }
        try check(status)
    }

    private func baseQuery(for key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw SecretStoreError.keychain(status: status) }
    }
}
