/// Who is signed in, as the app shows it.
public struct UserProfile: Equatable, Sendable {
    public let displayName: String

    public init(displayName: String) {
        self.displayName = displayName
    }

    /// The first given name, for greetings ("Welcome back, Alex").
    public var firstName: String {
        displayName.split(separator: " ").first.map(String.init) ?? displayName
    }

    /// Up to two initials for the avatar: "Alex Demo" → "AD".
    public var initials: String {
        displayName.split(separator: " ").prefix(2).compactMap(\.first).map { String($0).uppercased() }.joined()
    }
}

/// Asks the server who is signed in. Implemented by `Networking`.
public protocol ProfileRepository: Sendable {
    func profile(accessToken: String) async throws -> UserProfile
}
