import AppSecurity
import Core
import Foundation

@testable import TransfersFeature

struct FakeAccounts: AccountsRepository {
    var accounts: [Account] = [.everyday, .savings]
    func accounts() async throws -> [Account] { accounts }
    func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<Transaction> {
        Page(items: [], nextCursor: nil)
    }
}

extension Account {
    static let everyday = Account(
        id: "acc-1", name: "Everyday", number: "CF000000004821", balance: 900, currency: "USD")
    static let savings = Account(
        id: "acc-2", name: "Savings", number: "CF000000009034", balance: 15_600, currency: "USD")
}

extension Beneficiary {
    static let sam = Beneficiary(id: "ben-1", name: "Sam Sample", accountNumber: "CF000000000003")
}

let sampleReceipt = TransferReceipt(
    id: "trf-1", toName: "Sam Sample", toAccountNumber: "CF000000000003", amount: 50, currency: "USD", note: nil,
    createdAt: Date(timeIntervalSince1970: 1_769_860_800)
)

/// Answers sends with scripted results and records each idempotency key.
actor FakeTransfers: TransfersRepository {
    private var sendResults: [Result<TransferReceipt, TransferError>]
    private(set) var keys: [String] = []
    private(set) var saved: [Beneficiary] = [.sam]
    private(set) var scheduledDays: [Date] = []

    init(send: [Result<TransferReceipt, TransferError>] = [.success(sampleReceipt)]) {
        sendResults = send
    }

    func beneficiaries() async throws -> [Beneficiary] { saved }

    func addBeneficiary(name: String, accountNumber: String) async throws -> Beneficiary {
        let new = Beneficiary(id: "ben-\(saved.count + 1)", name: name, accountNumber: accountNumber)
        saved.append(new)
        return new
    }

    func removeBeneficiary(id: String) async throws {
        saved.removeAll { $0.id == id }
    }

    func send(_ intent: TransferIntent) async throws -> TransferReceipt {
        keys.append(intent.idempotencyKey)
        return try sendResults.removeFirst().get()
    }

    func scheduledTransfers() async throws -> [ScheduledTransfer] { [] }

    func schedule(_ request: TransferRequest, on day: Date) async throws -> ScheduledTransfer {
        scheduledDays.append(day)
        return ScheduledTransfer(
            id: "sch-1", toName: "Sam Sample", amount: request.amount, currency: "USD", executeOn: day)
    }
}

@MainActor
final class FakeStepUp: StepUpConfirming {
    var result: StepUpResult
    private(set) var reasons: [String] = []

    init(_ result: StepUpResult = .confirmed) {
        self.result = result
    }

    func confirm(reason: String) async -> StepUpResult {
        reasons.append(reason)
        return result
    }
}

@MainActor
final class FakeFlags: FeatureFlags {
    var enabled: Set<Flag>

    init(_ enabled: Set<Flag> = []) {
        self.enabled = enabled
    }

    func isEnabled(_ flag: Flag) -> Bool { enabled.contains(flag) }
}

/// Hides everything but the last four; the real masking has its own tests in `LegacyMasking`.
struct FakeMasker: AccountMasker {
    func maskedAccountNumber(_ number: String) -> String { "•••• \(number.suffix(4))" }
    func maskedCardNumber(_ number: String) -> String { "•••• •••• •••• \(number.suffix(4))" }
}
