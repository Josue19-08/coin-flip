import Core
import Observation

/// The few latest movements shown under "Recent" on the home tab: the first page of the main
/// account's history, cut to a handful. Secondary data: a failure leaves the list as it was.
@MainActor @Observable
public final class RecentActivityModel {
    public private(set) var items: [Core.Transaction] = []
    /// `true` once a load has finished, so "no activity yet" is not shown while it is still on its way.
    public private(set) var hasLoaded = false

    static let limit = 3

    private let repository: any AccountsRepository
    private let onSessionExpired: @MainActor () async -> Void

    init(repository: any AccountsRepository, onSessionExpired: @escaping @MainActor () async -> Void) {
        self.repository = repository
        self.onSessionExpired = onSessionExpired
    }

    /// A model fixed with some items, for snapshot tests and previews.
    init(items: [Core.Transaction]) {
        self.items = items
        hasLoaded = true
        repository = NoTransactions()
        onSessionExpired = {}
    }

    public func load(accountID: String) async {
        do {
            let page = try await repository.transactions(accountID: accountID, query: TransactionQuery(), cursor: nil)
            items = Array(page.items.prefix(Self.limit))
            hasLoaded = true
        } catch AppError.sessionExpired {
            await onSessionExpired()
        } catch {
            hasLoaded = true
        }
    }
}

private struct NoTransactions: AccountsRepository {
    func accounts() async throws -> [Account] { [] }
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}
