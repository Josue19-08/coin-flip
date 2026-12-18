import Foundation
import Observation

/// Features that can be switched on and off without a release (ADR-003).
public enum Flag: String, CaseIterable, Sendable {
    case scheduledTransfers

    /// The value bundled in the app: off for new features, the safe default.
    public var bundledValue: Bool {
        switch self {
        case .scheduledTransfers: false
        }
    }
}

/// What screens ask; tests pass a fake.
@MainActor
public protocol FeatureFlags: AnyObject {
    func isEnabled(_ flag: Flag) -> Bool
}

/// The app's flags: the server's answer, else the last one it gave, else the bundled value (#39).
///
/// Never blocks the app: until a refresh succeeds, the cached or bundled values answer.
@MainActor @Observable
public final class FeatureFlagStore: FeatureFlags {
    public private(set) var values: [Flag: Bool]

    private let fetch: @Sendable () async throws -> [Flag: Bool]
    private let cache: UserDefaults

    /// `fetch` asks the server. Flags are not secrets, so the last answer lives in `UserDefaults`.
    public init(fetch: @escaping @Sendable () async throws -> [Flag: Bool], suiteName: String? = nil) {
        self.fetch = fetch
        cache = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
        var known: [Flag: Bool] = [:]
        for flag in Flag.allCases {
            known[flag] = (cache.object(forKey: Self.cacheKey(flag)) as? Bool) ?? flag.bundledValue
        }
        values = known
    }

    public func isEnabled(_ flag: Flag) -> Bool {
        values[flag] ?? flag.bundledValue
    }

    /// At launch and on returning to the foreground. A failure keeps what is known.
    public func refresh() async {
        guard let fresh = try? await fetch() else { return }
        for (flag, value) in fresh {
            values[flag] = value
            cache.set(value, forKey: Self.cacheKey(flag))
        }
    }

    private static func cacheKey(_ flag: Flag) -> String { "flags.\(flag.rawValue)" }
}
