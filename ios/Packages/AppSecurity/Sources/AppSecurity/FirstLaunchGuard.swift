import Foundation

/// Clears what an earlier install left in the Keychain.
///
/// Deleting the app removes its `UserDefaults` but may keep its Keychain items. A missing flag in
/// `UserDefaults` therefore means "first launch after an install": any token found then belongs to
/// an old install and is removed.
public struct FirstLaunchGuard: Sendable {
    static let flagKey = "app.coinflip.hasLaunchedBefore"

    private let store: any TokenStore
    /// `nil` is the app's standard `UserDefaults`; tests pass their own suite.
    private let suiteName: String?

    public init(store: any TokenStore, suiteName: String? = nil) {
        self.store = store
        self.suiteName = suiteName
    }

    /// Call once at launch, before reading the session.
    public func clearLeftoversIfFirstLaunch() async throws {
        guard !defaults.bool(forKey: Self.flagKey) else { return }
        try await store.clear()
        defaults.set(true, forKey: Self.flagKey)
    }

    private var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }
}
