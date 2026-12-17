import Foundation
import os

/// A Face ID key store in memory, for tests and previews. `face` says what the next prompts do.
public final class InMemoryBiometricKeyStore: BiometricKeyStore {
    public enum Face: Sendable {
        /// The enrolled face looks at the phone.
        case match
        case cancel
        case noMatch
    }

    private struct State {
        var key: Data?
        var face: Face
        var reads = 0
    }

    private let state: OSAllocatedUnfairLock<State>

    public init(face: Face = .match) {
        state = OSAllocatedUnfairLock(initialState: State(face: face))
    }

    /// Changes what the next prompts do.
    public func setFace(_ face: Face) {
        state.withLock { $0.face = face }
    }

    /// How many times Face ID was asked.
    public var reads: Int { state.withLock { $0.reads } }

    public var hasKey: Bool { state.withLock { $0.key != nil } }

    /// Like enrolling a new face in Settings: iOS drops the item.
    public func enrollNewFace() {
        state.withLock { $0.key = nil }
    }

    public func save(_ key: Data) throws {
        state.withLock { $0.key = key }
    }

    public func read(reason: String) async -> BiometricKeyRead {
        state.withLock { state in
            state.reads += 1
            guard let key = state.key else { return .invalidated }
            switch state.face {
            case .match: return .key(key)
            case .cancel: return .cancelled
            case .noMatch: return .failed
            }
        }
    }

    public func remove() throws {
        state.withLock { $0.key = nil }
    }
}
