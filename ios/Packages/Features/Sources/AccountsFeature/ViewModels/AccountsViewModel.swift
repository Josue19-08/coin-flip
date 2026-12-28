import Core
import Observation

/// State and actions of the dashboard (ADR-001: the view only reads this).
@MainActor @Observable
public final class AccountsViewModel {
    public private(set) var state: ViewState<AccountsSummary> = .idle

    private let loadAccounts: LoadAccountsUseCase
    private let onSessionExpired: @MainActor () async -> Void

    private let pace: LoadingPace

    /// `onSessionExpired` returns the user to sign-in (the app's root router does it).
    public init(
        loadAccounts: LoadAccountsUseCase,
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) {
        self.pace = pace
        self.loadAccounts = loadAccounts
        self.onSessionExpired = onSessionExpired
    }

    /// A model fixed in one state, for snapshot tests and previews.
    init(state: ViewState<AccountsSummary>) {
        self.state = state
        pace = .instant
        loadAccounts = LoadAccountsUseCase(repository: NoAccounts())
        onSessionExpired = {}
    }

    /// First load and "try again". Pull-to-refresh keeps the accounts on screen while it reloads.
    public func load() async {
        var shown = LoadingPace.instant
        if !state.isLoaded {
            state = .loading
            shown = pace
        }
        do {
            let summary = try await shown.hold { try await loadAccounts.execute() }
            state = summary.accounts.isEmpty ? .empty : .loaded(summary)
        } catch AppError.sessionExpired {
            await onSessionExpired()
        } catch let error as AppError {
            state = .failed(error.feedback)
        } catch is CancellationError {
            // The screen went away.
        } catch {
            state = .failed(AppError.unexpected.feedback)
        }
    }
}

/// Used by the fixed-state model: never asked, because that model never loads.
private struct NoAccounts: AccountsRepository {
    func accounts() async throws -> [Account] { [] }
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}
