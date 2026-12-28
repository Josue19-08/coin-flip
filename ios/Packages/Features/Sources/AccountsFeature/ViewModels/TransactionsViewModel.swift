import Core
import Foundation
import Observation

/// State and actions of one account's transactions list (RF-04).
///
/// The kind and month filters go to the server and start the list again; the search box filters
/// what is already loaded. Both use the key path filters from Core.
@MainActor @Observable
public final class TransactionsViewModel {
    public let account: Account
    public private(set) var query = TransactionQuery()
    public private(set) var isThisMonth = false
    public var searchText = ""
    public private(set) var paginator: Paginator<Transaction>

    private let repository: any AccountsRepository
    /// Days are cut in this calendar's time zone.
    let calendar: Calendar
    private let now: @Sendable () -> Date
    private let pace: LoadingPace
    private let onSessionExpired: @MainActor () async -> Void

    public init(
        account: Account,
        repository: any AccountsRepository,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date = { Date() },
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) {
        self.account = account
        self.repository = repository
        self.calendar = calendar
        self.now = now
        self.pace = pace
        self.onSessionExpired = onSessionExpired
        paginator = Self.makePaginator(
            repository: repository, accountID: account.id, query: TransactionQuery(), pace: pace)
    }

    /// Loaded transactions that match the search, grouped by day, newest first.
    public var days: [TransactionDay] {
        paginator.items.filtered(by: searchFilters).groupedByDay(calendar: calendar)
    }

    public var isFiltering: Bool {
        query != TransactionQuery() || !searchText.isEmpty
    }

    /// Nothing left to load and nothing to show.
    public var isEmpty: Bool {
        !paginator.hasMore && !paginator.isLoading && paginator.error == nil && days.isEmpty
    }

    public func loadMore() async {
        await paginator.loadNext()
        if paginator.error == .sessionExpired { await onSessionExpired() }
    }

    /// `nil` shows both kinds.
    public func show(kind: Transaction.Kind?) {
        guard query.kind != kind else { return }
        query.kind = kind
        restart()
    }

    public func toggleThisMonth() {
        isThisMonth.toggle()
        query.dates = isThisMonth ? calendar.dateInterval(of: .month, for: now()).map { $0.start...$0.end } : nil
        restart()
    }

    public func clearFilters() {
        searchText = ""
        isThisMonth = false
        guard query != TransactionQuery() else { return }
        query = TransactionQuery()
        restart()
    }

    private var searchFilters: [Filter<Transaction>] {
        let text = searchText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        return [Filter { $0.description.localizedCaseInsensitiveContains(text) }]
    }

    /// A new list for the new query; the old one's late pages are ignored by its own `reset`.
    private func restart() {
        paginator.reset()
        paginator = Self.makePaginator(repository: repository, accountID: account.id, query: query, pace: pace)
    }

    private static func makePaginator(
        repository: any AccountsRepository,
        accountID: String,
        query: TransactionQuery,
        pace: LoadingPace
    ) -> Paginator<Transaction> {
        Paginator(pace: pace) { cursor in
            try await repository.transactions(accountID: accountID, query: query, cursor: cursor)
        }
    }
}
