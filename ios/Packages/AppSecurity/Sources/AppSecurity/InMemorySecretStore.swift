import Foundation
import os

/// A secret store that lives in memory. For tests and previews; it forgets everything on exit.
public final class InMemorySecretStore: SecretStore {
    private let storage = OSAllocatedUnfairLock(initialState: [String: Data]())

    public init() {}

    public func set(_ value: Data, for key: String) throws {
        storage.withLock { $0[key] = value }
    }

    public func value(for key: String) throws -> Data? {
        storage.withLock { $0[key] }
    }

    public func remove(_ key: String) throws {
        storage.withLock { _ = $0.removeValue(forKey: key) }
    }

    /// The names of everything stored, so tests can check what was (not) kept.
    var keys: Set<String> {
        storage.withLock { Set($0.keys) }
    }
}
