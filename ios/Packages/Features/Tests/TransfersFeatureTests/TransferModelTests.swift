import AppSecurity
import Core
import Foundation
import Testing

@testable import TransfersFeature

@MainActor
struct TransferModelTests {
    private let english = Locale(identifier: "en_US")

    private func makeModel(
        transfers: FakeTransfers = FakeTransfers(),
        stepUp: FakeStepUp = FakeStepUp(),
        flags: FakeFlags = FakeFlags()
    ) async -> TransferModel {
        let model = TransferModel(
            accounts: FakeAccounts(), transfers: transfers,
            send: SendTransferUseCase(repository: transfers) { _ in },
            stepUp: stepUp, flags: flags
        )
        await model.load()
        return model
    }

    @Test func loading_picksTheFirstAccountAsSource() async {
        let model = await makeModel()

        #expect(model.fromAccountID == "acc-1")
        #expect(model.beneficiaries == [.sam])
        #expect(model.otherAccounts == [.savings])
    }

    @Test func review_needsADestination() async {
        let model = await makeModel()
        model.amountText = "50"

        #expect(!model.review(locale: english))
        #expect(model.formError != nil)
    }

    @Test(arguments: ["", "abc", "0", "10.505", "5000.01", "900.01"])
    func review_refusesBadAmounts(text: String) async {
        let model = await makeModel()
        model.destination = .beneficiary(id: "ben-1")
        model.amountText = text

        #expect(!model.review(locale: english))
        #expect(model.request == nil)
    }

    @Test func review_readsTheAmountInTheUsersLanguage() async {
        let model = await makeModel()
        model.destination = .ownAccount(id: "acc-2")
        model.amountText = "12,50"

        #expect(model.review(locale: Locale(identifier: "es_ES")))
        #expect(model.request?.amount == Decimal(string: "12.5"))
    }

    @Test func confirm_asksFaceIDThenSendsAndShowsTheReceipt() async {
        let stepUp = FakeStepUp()
        let model = await makeModel(stepUp: stepUp)
        model.destination = .beneficiary(id: "ben-1")
        model.amountText = "50"
        model.review(locale: english)

        await model.confirm(reason: "Send 50")

        #expect(stepUp.reasons == ["Send 50"])
        #expect(model.receipt == sampleReceipt)
    }

    @Test func aCancelledFaceID_sendsNothing() async {
        let transfers = FakeTransfers()
        let model = await makeModel(transfers: transfers, stepUp: FakeStepUp(.cancelled))
        model.destination = .beneficiary(id: "ben-1")
        model.amountText = "50"
        model.review(locale: english)

        await model.confirm(reason: "Send 50")

        #expect(model.receipt == nil)
        #expect(await transfers.keys.isEmpty)
    }

    @Test func tryingAgainAfterAFailure_reusesTheSameKey() async {
        let outage = Result<TransferReceipt, TransferError>.failure(.failed(.serverUnavailable))
        let transfers = FakeTransfers(send: [outage, outage, outage, .success(sampleReceipt)])
        let model = await makeModel(transfers: transfers)
        model.destination = .beneficiary(id: "ben-1")
        model.amountText = "50"
        model.review(locale: english)

        await model.confirm(reason: "Send 50")
        #expect(model.sendError != nil)
        await model.confirm(reason: "Send 50")

        #expect(model.receipt == sampleReceipt)
        let keys = await transfers.keys
        #expect(keys.count == 4)
        #expect(Set(keys).count == 1)
    }

    @Test func anotherTransfer_getsANewKey() async {
        let transfers = FakeTransfers(send: [.success(sampleReceipt), .success(sampleReceipt)])
        let model = await makeModel(transfers: transfers)
        for _ in 0..<2 {
            model.destination = .beneficiary(id: "ben-1")
            model.amountText = "50"
            model.review(locale: english)
            await model.confirm(reason: "Send 50")
            model.startOver()
        }

        #expect(Set(await transfers.keys).count == 2)
    }

    @Test func scheduling_isOnlyOfferedWithTheFlag() async {
        #expect(!(await makeModel()).canSchedule)
        #expect(await makeModel(flags: FakeFlags([.scheduledTransfers])).canSchedule)
    }

    @Test func aScheduledTransfer_isScheduledNotSent() async {
        let transfers = FakeTransfers()
        let model = await makeModel(transfers: transfers, flags: FakeFlags([.scheduledTransfers]))
        model.destination = .beneficiary(id: "ben-1")
        model.amountText = "50"
        model.isScheduled = true
        model.review(locale: english)

        await model.confirm(reason: "Schedule 50")

        #expect(model.scheduled != nil)
        #expect(await transfers.keys.isEmpty)
        #expect(await transfers.scheduledDays.count == 1)
    }
}

@MainActor
struct BeneficiariesModelTests {
    @Test func saving_needsAValidAccountNumberAndFaceID() async {
        let transfers = FakeTransfers()
        let stepUp = FakeStepUp(.cancelled)
        let model = BeneficiariesModel(transfers: transfers, stepUp: stepUp)
        model.newName = "Ana"
        model.newAccountNumber = "CF12"
        #expect(!model.canSave)

        model.newAccountNumber = "cf000000000009"
        #expect(model.canSave)
        #expect(!(await model.save(reason: "Save")))
        #expect(await transfers.saved.count == 1)

        stepUp.result = .confirmed
        #expect(await model.save(reason: "Save"))
        #expect(await transfers.saved.last?.accountNumber == "CF000000000009")
    }

    @Test func removing_reloadsTheList() async {
        let model = BeneficiariesModel(transfers: FakeTransfers(), stepUp: FakeStepUp())
        await model.load()

        await model.remove(.sam)

        #expect(model.state == .empty)
    }
}

@MainActor
struct BeneficiarySearchTests {
    private let list = [
        Beneficiary.sam, Beneficiary(id: "ben-2", name: "Lucía Campos", accountNumber: "CF000000007745"),
    ]

    @Test(arguments: [("lucia", ["ben-2"]), ("0003", ["ben-1"]), (" ", ["ben-1", "ben-2"]), ("zzz", [])])
    func search_looksInNamesAndNumbers(query: String, expected: [String]) {
        #expect(BeneficiariesModel.matching(query, in: list).map(\.id) == expected)
    }
}

@MainActor
struct TransfersFlowTests {
    @Test func aValidForm_opensTheSummary_andDoneGoesBackToAnEmptyForm() async {
        let flow = TransfersFlow(
            accounts: FakeAccounts(), transfers: FakeTransfers(), stepUp: FakeStepUp(), flags: FakeFlags(),
            masker: FakeMasker(),
            onSessionExpired: {}
        )
        await flow.transfer.load()
        flow.transfer.destination = .beneficiary(id: "ben-1")
        flow.transfer.amountText = "50"

        flow.review(locale: Locale(identifier: "en_US"))
        #expect(flow.path == [.summary])

        await flow.transfer.confirm(reason: "Send")
        flow.showResult()
        #expect(flow.path == [.summary, .receipt])

        flow.finish()
        #expect(flow.path.isEmpty)
        #expect(flow.transfer.amountText.isEmpty)
    }

    @Test func sending_showsTheReceiptAndThenHidesTheSendingScreen() async {
        let flow = TransfersFlow(
            accounts: FakeAccounts(), transfers: FakeTransfers(), stepUp: FakeStepUp(), flags: FakeFlags(),
            masker: FakeMasker(),
            onSessionExpired: {}
        )
        await flow.transfer.load()
        flow.transfer.destination = .beneficiary(id: "ben-1")
        flow.transfer.amountText = "50"
        flow.review(locale: Locale(identifier: "en_US"))

        await flow.send(reason: "Send", hold: .zero)

        #expect(flow.path == [.summary, .receipt])
        #expect(!flow.showsProcessing)
    }

    @Test func aCancelledFaceID_staysOnTheSummary() async {
        let flow = TransfersFlow(
            accounts: FakeAccounts(), transfers: FakeTransfers(), stepUp: FakeStepUp(.cancelled),
            flags: FakeFlags(),
            masker: FakeMasker(), onSessionExpired: {}
        )
        await flow.transfer.load()
        flow.transfer.destination = .beneficiary(id: "ben-1")
        flow.transfer.amountText = "50"
        flow.review(locale: Locale(identifier: "en_US"))

        await flow.send(reason: "Send", hold: .zero)

        #expect(flow.path == [.summary])
        #expect(!flow.showsProcessing)
    }
}
