import Foundation

/// A condition on any value, built from a key path to one of its properties (#30).
///
/// `.equal(\.kind, .debit)` and `.between(\.occurredAt, weekAgo...now)` work for any type and any
/// property, so a new filter is a line, not a new function.
public struct Filter<Root>: Sendable {
    private let test: @Sendable (Root) -> Bool

    public init(_ test: @escaping @Sendable (Root) -> Bool) {
        self.test = test
    }

    public func matches(_ value: Root) -> Bool { test(value) }

    public static func equal<Value: Equatable & Sendable>(
        _ property: KeyPath<Root, Value> & Sendable,
        _ expected: Value
    ) -> Filter {
        Filter { $0[keyPath: property] == expected }
    }

    public static func between<Value: Comparable & Sendable>(
        _ property: KeyPath<Root, Value> & Sendable,
        _ range: ClosedRange<Value>
    ) -> Filter {
        Filter { range.contains($0[keyPath: property]) }
    }
}

extension Sequence {
    /// The elements that pass every filter. No filters keeps everything.
    public func filtered(by filters: [Filter<Element>]) -> [Element] {
        filter { element in filters.allSatisfy { $0.matches(element) } }
    }
}

extension TransactionQuery {
    /// The same conditions as the server applies, for lists already in memory.
    public var filters: [Filter<Transaction>] {
        var filters: [Filter<Transaction>] = []
        if let kind { filters.append(.equal(\.kind, kind)) }
        if let dates { filters.append(.between(\.occurredAt, dates)) }
        return filters
    }
}

/// One section of the transactions list: a day, its transactions and their net total.
public struct TransactionDay: Identifiable, Equatable, Sendable {
    public let day: Date
    public let transactions: [Transaction]
    public let total: Decimal

    public var id: Date { day }
}

extension Sequence where Element == Transaction {
    /// Groups by calendar day, newest day first; each day keeps the server's order.
    public func groupedByDay(calendar: Calendar = .current) -> [TransactionDay] {
        Dictionary(grouping: self) { calendar.startOfDay(for: $0.occurredAt) }
            .map { day, transactions in
                TransactionDay(
                    day: day,
                    transactions: transactions,
                    total: transactions.map(\.signedAmount).reduce(.zero, +)
                )
            }
            .sorted { $0.day > $1.day }
    }
}
