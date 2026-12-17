import Core
import Foundation
import Testing

@testable import AccountsFeature

/// Answers with a fixed result and counts calls.
actor FakeAccounts: AccountsRepository {
    private let result: Result<[Account], AppError>
    private(set) var calls = 0

    init(_ result: Result<[Account], AppError>) {
        self.result = result
    }

    func accounts() async throws -> [Account] {
        calls += 1
        return try result.get()
    }

    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}

extension Account {
    static let everyday = Account(id: "a", name: "Everyday", number: "CF01", balance: 1250, currency: "USD")
}

@MainActor
struct AccountsViewModelTests {
    private func makeModel(
        _ result: Result<[Account], AppError>,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) -> AccountsViewModel {
        AccountsViewModel(
            loadAccounts: LoadAccountsUseCase(repository: FakeAccounts(result)),
            onSessionExpired: onSessionExpired
        )
    }

    @Test func startsIdle() {
        #expect(makeModel(.success([])).state == .idle)
    }

    @Test func withAccounts_isLoaded() async {
        let model = makeModel(.success([.everyday]))

        await model.load()

        #expect(model.state == .loaded(AccountsSummary(accounts: [.everyday])))
    }

    @Test func withNoAccounts_isEmpty() async {
        let model = makeModel(.success([]))

        await model.load()

        #expect(model.state == .empty)
    }

    @Test(arguments: [AppError.offline, .serverUnavailable, .unexpected])
    func aFailure_showsItsMessage(error: AppError) async {
        let model = makeModel(.failure(error))

        await model.load()

        #expect(model.state == .failed(error.feedback))
    }

    @Test func anExpiredSession_goesBackToSignIn() async {
        var signedOut = false
        let model = makeModel(.failure(.sessionExpired)) { signedOut = true }

        await model.load()

        #expect(signedOut)
    }

    @Test func showsLoadingWhileTheFirstLoadRuns() async {
        let repository = GatedAccounts()
        let model = AccountsViewModel(loadAccounts: LoadAccountsUseCase(repository: repository))

        let task = Task { await model.load() }
        await repository.waitUntilAsked()
        let during = model.state
        await repository.open()
        await task.value

        #expect(during == .loading)
        #expect(model.state == .loaded(AccountsSummary(accounts: [.everyday])))
    }
}

/// Holds the answer until the test opens it, so "while loading" is a moment the test controls.
actor GatedAccounts: AccountsRepository {
    private var asked: CheckedContinuation<Void, Never>?
    private var gate: CheckedContinuation<Void, Never>?
    private var wasAsked = false

    func accounts() async throws -> [Account] {
        wasAsked = true
        asked?.resume()
        asked = nil
        await withCheckedContinuation { gate = $0 }
        return [.everyday]
    }

    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }

    func waitUntilAsked() async {
        if wasAsked { return }
        await withCheckedContinuation { asked = $0 }
    }

    func open() {
        gate?.resume()
        gate = nil
    }
}
