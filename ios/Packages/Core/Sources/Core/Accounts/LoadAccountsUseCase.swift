import Foundation

/// The dashboard's data: the accounts and the total of their balances.
public struct AccountsSummary: Equatable, Sendable {
    public let accounts: [Account]
    /// Sum of balances per currency, so different currencies never add up together.
    public let totals: [String: Decimal]

    public init(accounts: [Account]) {
        self.accounts = accounts
        totals = accounts.reduce(into: [:]) { totals, account in
            totals[account.currency, default: .zero] += account.balance
        }
    }
}

/// Loads the signed-in user's accounts for the dashboard.
public struct LoadAccountsUseCase: Sendable {
    private let repository: any AccountsRepository

    public init(repository: any AccountsRepository) {
        self.repository = repository
    }

    /// Throws `AppError`.
    public func execute() async throws -> AccountsSummary {
        AccountsSummary(accounts: try await repository.accounts())
    }
}
