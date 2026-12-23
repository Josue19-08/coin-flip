import AppSecurity
import Core
import Testing

@testable import CardsFeature

private actor FakeCards: CardsRepository {
    private var list = [Card(id: "c1", accountID: "a1", last4: "1234", blocked: false)]
    private(set) var changes: [Bool] = []

    func cards() async throws -> [Card] { list }

    func setBlocked(_ blocked: Bool, cardID: String) async throws -> Card {
        changes.append(blocked)
        list = list.map { Card(id: $0.id, accountID: $0.accountID, last4: $0.last4, blocked: blocked) }
        return list[0]
    }
}

@MainActor
private final class FakeStepUp: StepUpConfirming {
    var result: StepUpResult
    init(_ result: StepUpResult) { self.result = result }
    func confirm(reason: String) async -> StepUpResult { result }
}

@MainActor
struct CardsModelTests {
    private func loaded(_ stepUp: StepUpResult = .confirmed) async -> (CardsModel, FakeCards) {
        let repository = FakeCards()
        let model = CardsModel(cards: repository, masker: FakeMasker(), stepUp: FakeStepUp(stepUp))
        await model.load()
        return (model, repository)
    }

    private func firstCard(_ model: CardsModel) -> Card? {
        if case .loaded(let list) = model.state { return list.first }
        return nil
    }

    @Test func blocking_asksInADialogFirst() async throws {
        let (model, repository) = await loaded()
        let card = try #require(firstCard(model))

        await model.requestChange(card, block: true)

        #expect(model.pendingBlock == card)
        #expect(await repository.changes.isEmpty)
    }

    @Test func confirmingTheDialog_andFaceID_blocks() async throws {
        let (model, repository) = await loaded()
        await model.requestChange(try #require(firstCard(model)), block: true)

        await model.confirmPendingBlock()

        #expect(await repository.changes == [true])
        #expect(firstCard(model)?.blocked == true)
    }

    @Test(arguments: [StepUpResult.cancelled, .lockedOut])
    func withoutFaceIDOrThePin_nothingChanges(result: StepUpResult) async throws {
        let (model, repository) = await loaded(result)
        await model.requestChange(try #require(firstCard(model)), block: true)
        await model.confirmPendingBlock()
        await model.requestChange(try #require(firstCard(model)), block: false)

        #expect(await repository.changes.isEmpty)
    }

    @Test func unblocking_skipsTheDialogButNotFaceID() async throws {
        let (model, repository) = await loaded()
        let card = try #require(firstCard(model))

        await model.requestChange(card, block: false)

        #expect(model.pendingBlock == nil)
        #expect(await repository.changes == [false])
    }
}
