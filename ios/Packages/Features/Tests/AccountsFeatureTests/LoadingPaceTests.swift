import Core
import Testing

@testable import AccountsFeature

/// The models hold their answer only while the coin is on screen.
@MainActor
struct AccountsLoadingPaceTests {
    private let pace = LoadingPace(minimum: .milliseconds(300))

    @Test func firstLoad_isHeld_andRefreshIsNot() async {
        let model = AccountsViewModel(loadAccounts: LoadAccountsUseCase(repository: EmptyAccounts()), pace: pace)
        let clock = ContinuousClock()

        let first = await clock.measure { await model.load() }
        #expect(first >= .milliseconds(300))

        // Empty is not content: the coin shows again, so this reload is held too.
        let again = await clock.measure { await model.load() }
        #expect(again >= .milliseconds(300))
    }

    @Test func refreshOfContentOnScreen_isNotHeld() async {
        let model = AccountsViewModel(loadAccounts: LoadAccountsUseCase(repository: OneAccount()), pace: pace)
        await model.load()

        let refresh = await ContinuousClock().measure { await model.load() }
        #expect(refresh < .milliseconds(200))
    }
}

private struct EmptyAccounts: AccountsRepository {
    func accounts() async throws -> [Account] { [] }
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}

private struct OneAccount: AccountsRepository {
    func accounts() async throws -> [Account] {
        [Account(id: "1", name: "Everyday", number: "CF000000004821", balance: 10, currency: "USD")]
    }
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}
