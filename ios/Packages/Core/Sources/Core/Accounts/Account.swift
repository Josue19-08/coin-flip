import Foundation

/// A bank account of the signed-in user.
public struct Account: Identifiable, Equatable, Sendable, SensitiveValue {
    public let id: String
    public let name: String
    /// The full number. Screens show it masked.
    public let number: String
    public let balance: Decimal
    public let currency: String

    public init(id: String, name: String, number: String, balance: Decimal, currency: String) {
        self.id = id
        self.name = name
        self.number = number
        self.balance = balance
        self.currency = currency
    }

    public var description: String { "Account(\(id), number and balance redacted)" }
}

/// Money in or out of an account.
public struct Transaction: Identifiable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case credit
        case debit
    }

    public let id: String
    public let kind: Kind
    /// Always positive; `kind` says which way it went.
    public let amount: Decimal
    public let currency: String
    public let description: String
    public let occurredAt: Date

    public init(id: String, kind: Kind, amount: Decimal, currency: String, description: String, occurredAt: Date) {
        self.id = id
        self.kind = kind
        self.amount = amount
        self.currency = currency
        self.description = description
        self.occurredAt = occurredAt
    }

    /// Positive for money in, negative for money out: what sums and totals use.
    public var signedAmount: Decimal { kind == .credit ? amount : -amount }
}

/// One page of a list read by cursor. `nextCursor` is `nil` on the last page.
public struct Page<Item: Sendable>: Sendable {
    public let items: [Item]
    public let nextCursor: String?

    public init(items: [Item], nextCursor: String?) {
        self.items = items
        self.nextCursor = nextCursor
    }
}

extension Page: Equatable where Item: Equatable {}

/// What the server can filter by (RF-04). Every field is optional.
public struct TransactionQuery: Equatable, Sendable {
    public var kind: Transaction.Kind?
    /// Inclusive range of `occurredAt`.
    public var dates: ClosedRange<Date>?

    public init(kind: Transaction.Kind? = nil, dates: ClosedRange<Date>? = nil) {
        self.kind = kind
        self.dates = dates
    }
}

/// Reads accounts and transactions. Implemented by `Networking`; throws `AppError`.
public protocol AccountsRepository: Sendable {
    func accounts() async throws -> [Account]
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction>
}
