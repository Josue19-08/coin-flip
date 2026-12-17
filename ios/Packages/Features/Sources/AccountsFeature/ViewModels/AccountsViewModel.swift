import Core
import Observation

/// State and actions of the dashboard (ADR-001: the view only reads this).
@MainActor @Observable
public final class AccountsViewModel {
    public private(set) var state: ViewState<AccountsSummary> = .idle

    private let loadAccounts: LoadAccountsUseCase
    private let onSessionExpired: @MainActor () async -> Void

    /// `onSessionExpired` returns the user to sign-in (the app's root router does it).
    public init(
        loadAccounts: LoadAccountsUseCase,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) {
        self.loadAccounts = loadAccounts
        self.onSessionExpired = onSessionExpired
    }

    /// First load and "try again". Pull-to-refresh keeps the accounts on screen while it reloads.
    public func load() async {
        if case .loaded = state {} else { state = .loading }
        do {
            let summary = try await loadAccounts.execute()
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
