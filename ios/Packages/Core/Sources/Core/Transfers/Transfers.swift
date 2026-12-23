import Foundation

/// A saved destination for transfers to other people (RF-17).
public struct Beneficiary: Identifiable, Equatable, Hashable, Sendable, SensitiveValue {
    public let id: String
    public let name: String
    public let accountNumber: String

    public init(id: String, name: String, accountNumber: String) {
        self.id = id
        self.name = name
        self.accountNumber = accountNumber
    }

    public var description: String { "Beneficiary(\(id), name and number redacted)" }
}

/// Where the money goes: another own account or a saved beneficiary.
public enum TransferDestination: Equatable, Hashable, Sendable {
    case ownAccount(id: String)
    case beneficiary(id: String)
}

/// What the user asked to send.
public struct TransferRequest: Equatable, Sendable {
    public let fromAccountID: String
    public let destination: TransferDestination
    public let amount: Decimal
    public let note: String?

    public init(fromAccountID: String, destination: TransferDestination, amount: Decimal, note: String? = nil) {
        self.fromAccountID = fromAccountID
        self.destination = destination
        self.amount = amount
        self.note = note
    }
}

/// One transfer the user confirmed. Its idempotency key is made **once**, when the user
/// confirms, and every retry of this transfer sends the same key (#38).
public struct TransferIntent: Equatable, Sendable {
    public let request: TransferRequest
    public let idempotencyKey: String

    public init(request: TransferRequest, idempotencyKey: String = UUID().uuidString) {
        self.request = request
        self.idempotencyKey = idempotencyKey
    }
}

/// What the server answered: the receipt.
public struct TransferReceipt: Equatable, Sendable, SensitiveValue {
    public let id: String
    public let toName: String
    public let toAccountNumber: String
    public let amount: Decimal
    public let currency: String
    public let note: String?
    public let createdAt: Date

    public init(
        id: String, toName: String, toAccountNumber: String, amount: Decimal, currency: String, note: String?,
        createdAt: Date
    ) {
        self.id = id
        self.toName = toName
        self.toAccountNumber = toAccountNumber
        self.amount = amount
        self.currency = currency
        self.note = note
        self.createdAt = createdAt
    }

    public var description: String { "TransferReceipt(\(id), details redacted)" }
}

/// A transfer that will run on a future day (RF-09, behind the `scheduledTransfers` flag).
public struct ScheduledTransfer: Identifiable, Equatable, Sendable {
    public let id: String
    public let toName: String
    public let amount: Decimal
    public let currency: String
    /// Day it will run, in UTC.
    public let executeOn: Date

    public init(id: String, toName: String, amount: Decimal, currency: String, executeOn: Date) {
        self.id = id
        self.toName = toName
        self.amount = amount
        self.currency = currency
        self.executeOn = executeOn
    }
}

/// Why a transfer or a beneficiary change was refused.
public enum TransferError: Error, Hashable, Sendable {
    case amount(AmountError)
    case sameAccount
    /// The account or beneficiary does not exist (or is not the user's).
    case notFound
    case unknownAccount
    case ownAccount
    case alreadySaved
    case featureDisabled
    case dateNotInFuture
    case failed(AppError)
}

/// Talks to the transfers API. Implemented by `Networking`; throws `TransferError`.
public protocol TransfersRepository: Sendable {
    func beneficiaries() async throws -> [Beneficiary]
    func addBeneficiary(name: String, accountNumber: String) async throws -> Beneficiary
    func removeBeneficiary(id: String) async throws
    func send(_ intent: TransferIntent) async throws -> TransferReceipt
    func scheduledTransfers() async throws -> [ScheduledTransfer]
    func schedule(_ request: TransferRequest, on day: Date) async throws -> ScheduledTransfer
}

/// Sends a confirmed transfer, retrying network failures with the **same** idempotency key, so a
/// lost answer never turns into a second transfer (#38).
public struct SendTransferUseCase: Sendable {
    private let repository: any TransfersRepository
    private let maxAttempts: Int
    private let pause: @Sendable (Int) async throws -> Void

    /// `pause` waits before attempt `n` (2, 3…); tests pass one that does not wait.
    public init(
        repository: any TransfersRepository,
        maxAttempts: Int = 3,
        pause: @escaping @Sendable (Int) async throws -> Void = { attempt in
            try await Task.sleep(for: .milliseconds(400 * (attempt - 1)))
        }
    ) {
        self.repository = repository
        self.maxAttempts = maxAttempts
        self.pause = pause
    }

    /// Throws `TransferError`. Only failures where the transfer may or may not have happened
    /// (offline, server unavailable) are retried; a refusal is final.
    public func execute(_ intent: TransferIntent) async throws -> TransferReceipt {
        var attempt = 1
        while true {
            do {
                return try await repository.send(intent)
            } catch TransferError.failed(let error) where Self.isWorthRetrying(error) && attempt < maxAttempts {
                attempt += 1
                try await pause(attempt)
            }
        }
    }

    private static func isWorthRetrying(_ error: AppError) -> Bool {
        error == .offline || error == .serverUnavailable
    }
}
