import Foundation
import Testing

@testable import Core

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}()

/// 2026-01-31 12:00 UTC minus `hours`.
private func date(hoursAgo hours: Double) -> Date {
    Date(timeIntervalSince1970: 1_769_860_800 - hours * 3600)
}

private func txn(_ id: String, _ kind: Transaction.Kind, _ amount: Decimal, hoursAgo: Double) -> Transaction {
    Transaction(
        id: id, kind: kind, amount: amount, currency: "USD", description: id, occurredAt: date(hoursAgo: hoursAgo))
}

struct AccountsSummaryTests {
    @Test func totalsAddBalancesPerCurrency() {
        let summary = AccountsSummary(accounts: [
            Account(id: "a", name: "Everyday", number: "1", balance: Decimal(string: "1250.40") ?? 0, currency: "USD"),
            Account(id: "b", name: "Savings", number: "2", balance: 8300, currency: "USD"),
            Account(id: "c", name: "Travel", number: "3", balance: 100, currency: "EUR"),
        ])

        #expect(summary.totals == ["USD": Decimal(string: "9550.40"), "EUR": 100])
    }

    @Test func theUseCaseReturnsTheRepositorysAccounts() async throws {
        struct Repository: AccountsRepository {
            func accounts() async throws -> [Account] {
                [Account(id: "a", name: "Everyday", number: "1", balance: 10, currency: "USD")]
            }
            func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<
                Transaction
            > {
                Page(items: [], nextCursor: nil)
            }
        }

        let summary = try await LoadAccountsUseCase(repository: Repository()).execute()

        #expect(summary.accounts.map(\.id) == ["a"])
    }
}

struct FilterTests {
    private let all = [
        txn("coffee", .debit, 4, hoursAgo: 1),
        txn("salary", .credit, 1500, hoursAgo: 30),
        txn("rent", .debit, 800, hoursAgo: 80),
    ]

    @Test func equal_keepsOnlyMatchingValues() {
        #expect(all.filtered(by: [.equal(\.kind, .debit)]).map(\.id) == ["coffee", "rent"])
    }

    @Test func between_keepsAnInclusiveRange() {
        let filters: [Filter<Transaction>] = [.between(\.amount, 4...800)]
        #expect(all.filtered(by: filters).map(\.id) == ["coffee", "rent"])
    }

    @Test func severalFilters_mustAllPass() {
        let query = TransactionQuery(kind: .debit, dates: date(hoursAgo: 48)...date(hoursAgo: 0))
        #expect(all.filtered(by: query.filters).map(\.id) == ["coffee"])
    }

    @Test func noFilters_keepEverything() {
        #expect(all.filtered(by: TransactionQuery().filters).count == 3)
    }
}

struct GroupingTests {
    @Test func groupsByDayNewestFirstWithNetTotals() {
        let list = [
            txn("coffee", .debit, 4, hoursAgo: 1),
            txn("salary", .credit, 1500, hoursAgo: 2),
            txn("rent", .debit, 800, hoursAgo: 30),
        ]

        let days = list.groupedByDay(calendar: utc)

        #expect(days.map { $0.transactions.map(\.id) } == [["coffee", "salary"], ["rent"]])
        #expect(days.map(\.total) == [1496, -800])
        #expect(days[0].day == utc.startOfDay(for: date(hoursAgo: 0)))
    }

    @Test func anEmptyListHasNoDays() {
        #expect([Transaction]().groupedByDay(calendar: utc).isEmpty)
    }
}

private struct Item: Identifiable, Sendable, Equatable {
    let id: Int
}

/// Serves fixed pages and counts requests.
private actor FakePages {
    private(set) var requested: [String?] = []
    private let pages: [String?: Page<Item>]
    private let failFirst: Bool
    private var failed = false

    init(_ pages: [String?: Page<Item>], failFirst: Bool = false) {
        self.pages = pages
        self.failFirst = failFirst
    }

    func page(after cursor: String?) async throws -> Page<Item> {
        requested.append(cursor)
        if failFirst, !failed {
            failed = true
            throw AppError.offline
        }
        try await Task.sleep(for: .milliseconds(20))
        return pages[cursor] ?? Page(items: [], nextCursor: nil)
    }
}

@MainActor
struct PaginatorTests {
    private let pages = FakePages([
        nil: Page(items: [Item(id: 1), Item(id: 2)], nextCursor: "c2"),
        "c2": Page(items: [Item(id: 3)], nextCursor: nil),
    ])

    private func makePaginator(_ source: FakePages) -> Paginator<Item> {
        Paginator { cursor in try await source.page(after: cursor) }
    }

    @Test func pagesAddUpInOrderUntilTheLastOne() async {
        let paginator = makePaginator(pages)

        await paginator.loadNext()
        await paginator.loadNext()
        await paginator.loadNext()

        #expect(paginator.items.map(\.id) == [1, 2, 3])
        #expect(!paginator.hasMore)
        #expect(await pages.requested == [nil, "c2"])
    }

    @Test func askingTwiceAtOnce_requestsThePageOnce() async {
        let paginator = makePaginator(pages)

        async let first: Void = paginator.loadNext()
        async let second: Void = paginator.loadNext()
        _ = await (first, second)

        #expect(paginator.items.map(\.id) == [1, 2])
        #expect(await pages.requested == [nil])
    }

    @Test func aFailure_isKeptAndTheNextAttemptRetriesTheSamePage() async {
        let source = FakePages([nil: Page(items: [Item(id: 1)], nextCursor: nil)], failFirst: true)
        let paginator = makePaginator(source)

        await paginator.loadNext()
        #expect(paginator.error == .offline)
        await paginator.loadNext()

        #expect(paginator.error == nil)
        #expect(paginator.items.map(\.id) == [1])
        #expect(await source.requested == [nil, nil])
    }

    @Test func reset_startsAgainAndDropsAPageStillOnItsWay() async {
        let paginator = makePaginator(pages)
        await paginator.loadNext()

        async let late: Void = paginator.loadNext()
        await Task.yield()
        paginator.reset()
        await late

        #expect(paginator.items.isEmpty)
        #expect(paginator.hasMore)
    }
}
