/// A card of the signed-in user. Only the last 4 digits ever reach the app (RF-13).
public struct Card: Identifiable, Equatable, Sendable, CustomStringConvertible {
    public let id: String
    public let accountID: String
    public let last4: String
    public let blocked: Bool

    public init(id: String, accountID: String, last4: String, blocked: Bool) {
        self.id = id
        self.accountID = accountID
        self.last4 = last4
        self.blocked = blocked
    }

    /// What the UI shows and what a log would print: never more than the last 4 digits.
    public var masked: String { "•••• \(last4)" }

    public var description: String { "Card(\(id), \(masked), blocked: \(blocked))" }
}

/// Cards of the signed-in user. Implemented by `Networking`; throws `AppError`.
public protocol CardsRepository: Sendable {
    func cards() async throws -> [Card]
    func setBlocked(_ blocked: Bool, cardID: String) async throws -> Card
}

public enum PublicBlockError: Error, Equatable, Sendable {
    /// The server limits tries without a session (OWASP API4).
    case tooManyAttempts
    case failed(AppError)
}

/// Blocks a card without a session (RF-14). The answer never says whether the data matched.
public protocol PublicCardBlocking: Sendable {
    /// Throws `PublicBlockError`.
    func blockCard(username: String, last4: String) async throws
}
