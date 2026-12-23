import Core
import Foundation
import Testing

@testable import AccountsFeature

/// Serves transactions by page and records the queries it was asked.
actor FakeTransactions: AccountsRepository {
    private(set) var queries: [TransactionQuery] = []
    private let pages: [String?: Page<Transaction>]
    private let failure: AppError?

    init(pages: [String?: Page<Transaction>] = [:], failure: AppError? = nil) {
        self.pages = pages
        self.failure = failure
    }

    func accounts() async throws -> [Account] { [] }

    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        queries.append(query)
        if let failure { throw failure }
        return pages[cursor] ?? Page(items: [], nextCursor: nil)
    }
}

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}

/// 2026-01-31 12:00 UTC minus `days`.
private func txn(_ id: String, _ kind: Transaction.Kind, daysAgo: Double, _ text: String = "Coffee") -> Transaction {
    Transaction(
        id: id, kind: kind, amount: 10, currency: "USD", description: text,
        occurredAt: Date(timeIntervalSince1970: 1_769_860_800 - daysAgo * 86_400)
    )
}

@MainActor
struct TransactionsViewModelTests {
    private func makeModel(
        _ repository: FakeTransactions,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) -> TransactionsViewModel {
        TransactionsViewModel(
            account: .everyday, repository: repository, calendar: utc,
            now: { Date(timeIntervalSince1970: 1_769_860_800) }, onSessionExpired: onSessionExpired
        )
    }

    @Test func pagesBecomeDaysNewestFirst() async {
        let repository = FakeTransactions(pages: [
            nil: Page(items: [txn("a", .debit, daysAgo: 0), txn("b", .credit, daysAgo: 0)], nextCursor: "2"),
            "2": Page(items: [txn("c", .debit, daysAgo: 1)], nextCursor: nil),
        ])
        let model = makeModel(repository)

        await model.loadMore()
        await model.loadMore()

        #expect(model.days.map { $0.transactions.map(\.id) } == [["a", "b"], ["c"]])
        #expect(model.days.map(\.total) == [0, -10])
    }

    @Test func aKindFilter_startsAgainAndGoesToTheServer() async {
        let repository = FakeTransactions(pages: [nil: Page(items: [txn("a", .credit, daysAgo: 0)], nextCursor: nil)])
        let model = makeModel(repository)
        await model.loadMore()

        model.show(kind: .credit)
        #expect(model.paginator.items.isEmpty)
        await model.loadMore()

        #expect(await repository.queries.map(\.kind) == [nil, .credit])
        #expect(model.isFiltering)
    }

    @Test func thisMonth_asksForTheCurrentCalendarMonth() async {
        let repository = FakeTransactions()
        let model = makeModel(repository)

        model.toggleThisMonth()
        await model.loadMore()

        let dates = await repository.queries.last?.dates
        let january = utc.dateInterval(of: .month, for: Date(timeIntervalSince1970: 1_769_860_800))
        #expect(dates?.lowerBound == january?.start)
        #expect(dates?.upperBound == january?.end)
    }

    @Test func search_filtersWhatIsLoadedWithoutAskingTheServer() async {
        let items = [txn("a", .debit, daysAgo: 0, "Coffee"), txn("b", .debit, daysAgo: 0, "Groceries")]
        let repository = FakeTransactions(pages: [nil: Page(items: items, nextCursor: nil)])
        let model = makeModel(repository)
        await model.loadMore()

        model.searchText = "groc"

        #expect(model.days.flatMap(\.transactions).map(\.id) == ["b"])
        #expect(await repository.queries.count == 1)
    }

    @Test func clearFilters_removesSearchKindAndMonth() async {
        let model = makeModel(FakeTransactions())
        model.searchText = "x"
        model.show(kind: .debit)
        model.toggleThisMonth()

        model.clearFilters()

        #expect(!model.isFiltering)
        #expect(!model.isThisMonth)
    }

    @Test func noTransactions_isEmpty() async {
        let model = makeModel(FakeTransactions())

        await model.loadMore()

        #expect(model.isEmpty)
    }

    @Test func anExpiredSession_goesBackToSignIn() async {
        var signedOut = false
        let model = makeModel(FakeTransactions(failure: .sessionExpired)) { signedOut = true }

        await model.loadMore()

        #expect(signedOut)
    }

    @Test func offline_keepsTheErrorForARetry() async {
        let model = makeModel(FakeTransactions(failure: .offline))

        await model.loadMore()

        #expect(model.paginator.error == .offline)
        #expect(!model.isEmpty)
    }
}

@MainActor
struct AccountsFlowTests {
    @Test func selectingAnAccount_pushesItsTransactions() {
        let flow = AccountsFlow(repository: FakeTransactions(), masker: FakeMasker()) {}

        flow.showTransactions(of: .everyday)

        #expect(flow.path == [.transactions(accountID: "a")])
        #expect(flow.transactions["a"]?.account == .everyday)
    }
}
