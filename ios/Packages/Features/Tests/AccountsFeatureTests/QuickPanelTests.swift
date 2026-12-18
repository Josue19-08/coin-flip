import Core
import Testing

@testable import AccountsFeature

@MainActor
struct QuickPanelTests {
    @Test func history_opensTheFirstAccount_onceLoaded() async {
        let flow = AccountsFlow(repository: FakeAccounts(.success([.everyday]))) {}
        flow.showHistory()
        #expect(flow.path.isEmpty)

        await flow.accounts.load()
        flow.path = [.transactions(accountID: "other")]
        flow.showHistory()

        #expect(flow.path == [.transactions(accountID: "a")])
    }

    @Test func theTab_staysWithinReach() {
        #expect(QuickAccessModifier.clamped(-1) == 0.15)
        #expect(QuickAccessModifier.clamped(0.5) == 0.5)
        #expect(QuickAccessModifier.clamped(2) == 0.85)
    }
}
