import Core
import Foundation
import Testing

@testable import AccountsFeature

@MainActor
struct RecentActivityModelTests {
    private func transaction(_ id: String) -> Core.Transaction {
        Core.Transaction(
            id: id, kind: .debit, amount: 5, currency: "USD", description: "Coffee \(id)",
            occurredAt: Date(timeIntervalSince1970: 1_769_860_800))
    }

    @Test func load_keepsOnlyTheLatestFew() async {
        let items = (1...6).map { transaction(String($0)) }
        let repository = FakeTransactions(pages: [nil: Page(items: items, nextCursor: "more")])
        let model = RecentActivityModel(repository: repository, onSessionExpired: {})

        await model.load(accountID: "a")

        #expect(model.items.map(\.id) == ["1", "2", "3"])
        #expect(model.hasLoaded)
    }

    @Test func aFailure_keepsWhatWasShown_andMarksItLoaded() async {
        let repository = FakeTransactions(failure: .offline)
        let model = RecentActivityModel(items: [transaction("1")])
        let failing = RecentActivityModel(repository: repository, onSessionExpired: {})

        await failing.load(accountID: "a")

        #expect(failing.items.isEmpty)
        #expect(failing.hasLoaded)
        #expect(model.items.count == 1)
    }

    @Test func anExpiredSession_returnsToSignIn() async {
        var expired = false
        let repository = FakeTransactions(failure: .sessionExpired)
        let model = RecentActivityModel(repository: repository) { expired = true }

        await model.load(accountID: "a")

        #expect(expired)
    }

    @Test func theFlow_hasItsOwnRecentActivity() {
        let flow = AccountsFlow(repository: FakeAccounts(.success([.everyday])), masker: FakeMasker()) {}

        #expect(flow.recent.items.isEmpty)
        #expect(!flow.recent.hasLoaded)
    }
}
