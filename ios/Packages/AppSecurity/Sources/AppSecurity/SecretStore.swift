import Foundation

/// Somewhere to keep small secrets by name. The real one is the Keychain; tests use a fake.
public protocol SecretStore: Sendable {
    func set(_ value: Data, for key: String) throws
    /// The stored value, or `nil` when there is none.
    func value(for key: String) throws -> Data?
    /// Removes the value. Removing something that is not there is not an error.
    func remove(_ key: String) throws
}

public enum SecretStoreError: Error, Equatable, Sendable {
    /// The Keychain refused the operation. `status` is its `OSStatus` code.
    case keychain(status: Int32)
}
