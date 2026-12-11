import Foundation
import Security
import Testing

@testable import AppSecurity

/// These run against the real Keychain, which needs the app's identity. That is why they live here and
/// not in the AppSecurity package. Each test uses its own service name and cleans up after itself.
@Suite(.serialized) struct KeychainSecretStoreTests {
    private let service = "app.coinflip.tests.\(UUID().uuidString)"

    private func makeStore() -> KeychainSecretStore {
        KeychainSecretStore(service: service)
    }

    @Test func value_afterSet_isTheSameValue() throws {
        let store = makeStore()
        defer { try? store.remove("key") }

        try store.set(Data("secret".utf8), for: "key")

        #expect(try store.value(for: "key") == Data("secret".utf8))
    }

    @Test func set_overwritesThePreviousValue() throws {
        let store = makeStore()
        defer { try? store.remove("key") }
        try store.set(Data("one".utf8), for: "key")

        try store.set(Data("two".utf8), for: "key")

        #expect(try store.value(for: "key") == Data("two".utf8))
    }

    @Test func value_whenNothingIsStored_isNil() throws {
        #expect(try makeStore().value(for: "missing") == nil)
    }

    @Test func remove_deletesTheValueAndIgnoresMissingOnes() throws {
        let store = makeStore()
        try store.set(Data("secret".utf8), for: "key")

        try store.remove("key")
        try store.remove("key")

        #expect(try store.value(for: "key") == nil)
    }

    @Test func value_isSharedByEveryStoreWithTheSameService() throws {
        let first = makeStore()
        defer { try? first.remove("key") }
        try first.set(Data("secret".utf8), for: "key")

        #expect(try makeStore().value(for: "key") == Data("secret".utf8))
    }

    @Test func storedItem_isDeviceOnlyAndNeedsAPasscode() throws {
        let store = makeStore()
        defer { try? store.remove("key") }
        try store.set(Data("secret".utf8), for: "key")

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "key",
            kSecReturnAttributes as String: true,
        ]
        var result: AnyObject?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)

        let attributes = result as? [String: Any]
        let accessible = attributes?[kSecAttrAccessible as String] as? String
        #expect(accessible == kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly as String)
    }
}
