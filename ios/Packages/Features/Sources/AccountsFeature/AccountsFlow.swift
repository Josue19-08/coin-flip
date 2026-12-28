import Core
import Observation

/// Screens pushed inside the Accounts tab (ADR-002).
public enum AccountsRoute: Hashable, Sendable {
    case transactions(accountID: String)
}

/// The Accounts tab's router: its navigation path and the models of the screens on it.
///
/// Built when the user signs in and dropped on sign-out, so nothing loaded survives the session.
@MainActor @Observable
public final class AccountsFlow {
    public var path: [AccountsRoute] = []
    public let accounts: AccountsViewModel
    /// The latest movements for the home tab.
    public let recent: RecentActivityModel
    private(set) var transactions: [String: TransactionsViewModel] = [:]

    let masker: any AccountMasker
    private let repository: any AccountsRepository
    private let pace: LoadingPace
    private let onSessionExpired: @MainActor () async -> Void

    public init(
        repository: any AccountsRepository,
        masker: any AccountMasker,
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void
    ) {
        self.repository = repository
        self.masker = masker
        self.pace = pace
        self.onSessionExpired = onSessionExpired
        accounts = AccountsViewModel(
            loadAccounts: LoadAccountsUseCase(repository: repository),
            pace: pace,
            onSessionExpired: onSessionExpired
        )
        recent = RecentActivityModel(repository: repository, onSessionExpired: onSessionExpired)
    }

    public func showTransactions(of account: Account) {
        if transactions[account.id] == nil {
            transactions[account.id] = TransactionsViewModel(
                account: account,
                repository: repository,
                pace: pace,
                onSessionExpired: onSessionExpired
            )
        }
        path.append(.transactions(accountID: account.id))
    }

    /// "History" in the quick panel: the first account's transactions, once accounts have loaded.
    public func showHistory() {
        guard case .loaded(let summary) = accounts.state, let first = summary.accounts.first else { return }
        path = []
        showTransactions(of: first)
    }
}
