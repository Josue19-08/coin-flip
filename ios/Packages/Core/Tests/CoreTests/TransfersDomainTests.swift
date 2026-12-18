import Foundation
import Testing

@testable import Core

/// Answers each send with the next scripted result and records the keys it saw.
private actor ScriptedTransfers: TransfersRepository {
    private var results: [Result<TransferReceipt, TransferError>]
    private(set) var keys: [String] = []

    init(_ results: [Result<TransferReceipt, TransferError>]) {
        self.results = results
    }

    func beneficiaries() async throws -> [Beneficiary] { [] }
    func addBeneficiary(name: String, accountNumber: String) async throws -> Beneficiary {
        Beneficiary(id: "b", name: name, accountNumber: accountNumber)
    }
    func removeBeneficiary(id: String) async throws {}

    func scheduledTransfers() async throws -> [ScheduledTransfer] { [] }
    func schedule(_ request: TransferRequest, on day: Date) async throws -> ScheduledTransfer {
        ScheduledTransfer(id: "s", toName: "x", amount: request.amount, currency: "USD", executeOn: day)
    }

    func send(_ intent: TransferIntent) async throws -> TransferReceipt {
        keys.append(intent.idempotencyKey)
        return try results.removeFirst().get()
    }
}

private let receipt = TransferReceipt(
    id: "trf-1", toName: "Sam", toAccountNumber: "CF03", amount: 50, currency: "USD", note: nil,
    createdAt: Date(timeIntervalSince1970: 0)
)

struct SendTransferUseCaseTests {
    private let intent = TransferIntent(
        request: TransferRequest(fromAccountID: "a", destination: .beneficiary(id: "b"), amount: 50)
    )

    private func useCase(_ repository: ScriptedTransfers) -> SendTransferUseCase {
        SendTransferUseCase(repository: repository) { _ in }
    }

    @Test func aLostAnswer_isRetriedWithTheSameKey() async throws {
        let repository = ScriptedTransfers([.failure(.failed(.offline)), .success(receipt)])

        let result = try await useCase(repository).execute(intent)

        #expect(result == receipt)
        #expect(await repository.keys == [intent.idempotencyKey, intent.idempotencyKey])
    }

    @Test func aRefusal_isNotRetried() async {
        let repository = ScriptedTransfers([.failure(.amount(.insufficientFunds)), .success(receipt)])

        await #expect(throws: TransferError.amount(.insufficientFunds)) {
            try await useCase(repository).execute(intent)
        }
        #expect(await repository.keys.count == 1)
    }

    @Test func retriesStopAfterThreeAttempts() async {
        let repository = ScriptedTransfers(Array(repeating: .failure(.failed(.serverUnavailable)), count: 4))

        await #expect(throws: TransferError.failed(.serverUnavailable)) {
            try await useCase(repository).execute(intent)
        }
        #expect(await repository.keys.count == 3)
    }

    @Test func eachConfirmedTransfer_getsItsOwnKey() {
        let request = intent.request
        #expect(TransferIntent(request: request).idempotencyKey != TransferIntent(request: request).idempotencyKey)
    }
}

@MainActor
struct FeatureFlagStoreTests {
    private let suite = "FeatureFlagStoreTests.\(UUID().uuidString)"

    @Test func beforeAnyAnswer_newFeaturesAreOff() {
        let store = FeatureFlagStore(fetch: { [:] }, suiteName: suite)
        #expect(!store.isEnabled(.scheduledTransfers))
    }

    @Test func theServersAnswer_isUsed() async {
        let store = FeatureFlagStore(fetch: { [.scheduledTransfers: true] }, suiteName: suite)

        await store.refresh()

        #expect(store.isEnabled(.scheduledTransfers))
    }

    @Test func offline_theLastKnownAnswerIsKept() async {
        await FeatureFlagStore(fetch: { [.scheduledTransfers: true] }, suiteName: suite).refresh()

        let relaunched = FeatureFlagStore(fetch: { throw AppError.offline }, suiteName: suite)
        await relaunched.refresh()

        #expect(relaunched.isEnabled(.scheduledTransfers))
    }

    @Test func theServerCanSwitchItBackOff() async {
        let store = FeatureFlagStore(fetch: { [.scheduledTransfers: false] }, suiteName: suite)
        UserDefaults(suiteName: suite)?.set(true, forKey: "flags.scheduledTransfers")

        await store.refresh()

        #expect(!store.isEnabled(.scheduledTransfers))
    }
}
