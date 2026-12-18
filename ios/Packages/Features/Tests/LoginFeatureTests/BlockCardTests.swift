import Core
import Testing

@testable import LoginFeature

@MainActor
struct BlockCardTests {
    @Test func theShortcut_opensBlockCardWithoutASession() async {
        let harness = FlowHarness()
        await harness.flow.start()
        harness.flow.showSignIn()

        harness.flow.login?.blockCard()

        #expect(harness.flow.loggedOutPath == [.signIn, .blockCard])
        #expect(harness.flow.blockCard != nil)
    }

    @Test func sending_needsAUsernameAndFourDigits() async {
        let blocker = FakeCardBlocker()
        let model = BlockCardModel(blocker: blocker)
        model.username = "alex.demo"
        model.last4 = "123"
        #expect(!model.canSend)

        model.last4 = "1234"
        await model.send()

        #expect(model.isDone)
        #expect(await blocker.requests.map(\.1) == ["1234"])
    }

    @Test func tooManyTries_saysToWait() async {
        let model = BlockCardModel(blocker: FakeCardBlocker(tooMany: true))
        model.username = "alex.demo"
        model.last4 = "1234"

        await model.send()

        #expect(!model.isDone)
        #expect(model.error?.kind == .error)
    }

    @Test func backToHome_closesIt() async {
        let harness = FlowHarness()
        await harness.flow.start()
        harness.flow.showSignIn()
        harness.flow.login?.blockCard()

        harness.flow.closeBlockCard()

        #expect(harness.flow.loggedOutPath.isEmpty)
        #expect(harness.flow.blockCard == nil)
    }
}
