import Core
import Foundation

struct BeneficiaryDTO: Codable, Sendable {
    let id: String
    let name: String
    let accountNumber: String
}

struct BeneficiaryListDTO: Decodable, Sendable {
    let items: [BeneficiaryDTO]
}

private struct NewBeneficiaryDTO: Encodable {
    let name: String
    let accountNumber: String
}

private struct TransferRequestDTO: Encodable {
    let fromAccountId: String
    let toAccountId: String?
    let beneficiaryId: String?
    let amount: String
    let note: String?
}

struct TransferReceiptDTO: Decodable, Sendable {
    let id: String
    let toName: String
    let toAccountNumber: String
    let amount: String
    let currency: String
    let note: String?
    let createdAt: String
}

struct ScheduledTransferDTO: Decodable, Sendable {
    let id: String
    let toName: String
    let amount: String
    let currency: String
    let executeOn: String
}

struct ScheduledTransferListDTO: Decodable, Sendable {
    let items: [ScheduledTransferDTO]
}

private struct ScheduleRequestDTO: Encodable {
    let fromAccountId: String
    let toAccountId: String?
    let beneficiaryId: String?
    let amount: String
    let note: String?
    let executeOn: String
}

struct FlagsDTO: Decodable, Sendable {
    let scheduledTransfers: Bool
}

/// Beneficiaries and transfers over the API, reporting failures as `TransferError` (#33, #38).
public struct RemoteTransfersRepository: TransfersRepository {
    private let api: AuthorizedAPIClient

    public init(api: AuthorizedAPIClient) {
        self.api = api
    }

    public func beneficiaries() async throws -> [Beneficiary] {
        try await call {
            try await api.send(Request<BeneficiaryListDTO>.get("beneficiaries")) { $0.items.map(Self.beneficiary) }
        }
    }

    public func addBeneficiary(name: String, accountNumber: String) async throws -> Beneficiary {
        let request: Request<BeneficiaryDTO> = try .post(
            "beneficiaries", body: NewBeneficiaryDTO(name: name, accountNumber: accountNumber)
        )
        return try await call { try await api.send(request, map: Self.beneficiary) }
    }

    public func removeBeneficiary(id: String) async throws {
        try await call { try await api.send(Request<EmptyResponse>.delete("beneficiaries/\(id)")) { _ in () } }
    }

    /// Sends the intent's idempotency key, so a retry of this transfer can never move money twice.
    public func send(_ intent: TransferIntent) async throws -> TransferReceipt {
        let body = TransferRequestDTO(
            fromAccountId: intent.request.fromAccountID,
            toAccountId: intent.request.destination.ownAccountID,
            beneficiaryId: intent.request.destination.beneficiaryID,
            amount: intent.request.amount.contractString,
            note: intent.request.note
        )
        let request = try Request<TransferReceiptDTO>.post("transfers", body: body)
            .header("Idempotency-Key", intent.idempotencyKey)
        let receipt: TransferReceipt? = try await call { try await api.send(request, map: Self.receipt) }
        guard let receipt else { throw TransferError.failed(.unexpected) }
        return receipt
    }

    public func scheduledTransfers() async throws -> [ScheduledTransfer] {
        let list: [ScheduledTransfer?] = try await call {
            try await api.send(Request<ScheduledTransferListDTO>.get("transfers/scheduled")) {
                $0.items.map(Self.scheduled)
            }
        }
        return list.compactMap(\.self)
    }

    public func schedule(_ request: TransferRequest, on day: Date) async throws -> ScheduledTransfer {
        let body = ScheduleRequestDTO(
            fromAccountId: request.fromAccountID,
            toAccountId: request.destination.ownAccountID,
            beneficiaryId: request.destination.beneficiaryID,
            amount: request.amount.contractString,
            note: request.note,
            executeOn: Self.day.format(day)
        )
        let created: ScheduledTransfer? = try await call {
            try await api.send(
                try Request<ScheduledTransferDTO>.post("transfers/scheduled", body: body), map: Self.scheduled)
        }
        guard let created else { throw TransferError.failed(.unexpected) }
        return created
    }

    // MARK: Mapping

    /// `YYYY-MM-DD` in UTC, as the API writes days.
    private static let day = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()

    private static func scheduled(_ dto: ScheduledTransferDTO) -> ScheduledTransfer? {
        guard let amount = RemoteAccountsRepository.strictDecimal(dto.amount),
            let date = try? day.parse(dto.executeOn)
        else { return nil }
        return ScheduledTransfer(
            id: dto.id, toName: dto.toName, amount: amount, currency: dto.currency, executeOn: date)
    }

    private func call<Value: Sendable>(_ request: () async throws -> Value) async throws -> Value {
        do {
            return try await request()
        } catch let error as NetworkError {
            throw TransferError(error)
        } catch let error as AppError {
            throw TransferError.failed(error)
        }
    }

    private static func beneficiary(_ dto: BeneficiaryDTO) -> Beneficiary {
        Beneficiary(id: dto.id, name: dto.name, accountNumber: dto.accountNumber)
    }

    private static func receipt(_ dto: TransferReceiptDTO) -> TransferReceipt? {
        guard let amount = RemoteAccountsRepository.strictDecimal(dto.amount),
            let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(dto.createdAt)
        else { return nil }
        return TransferReceipt(
            id: dto.id, toName: dto.toName, toAccountNumber: dto.toAccountNumber, amount: amount,
            currency: dto.currency, note: dto.note, createdAt: date
        )
    }
}

/// Reads `GET /flags` for the `FeatureFlagStore` (ADR-003).
public struct RemoteFlagsSource: Sendable {
    private let api: AuthorizedAPIClient

    public init(api: AuthorizedAPIClient) {
        self.api = api
    }

    public func fetch() async throws -> [Flag: Bool] {
        try await api.send(Request<FlagsDTO>.get("flags")) { [.scheduledTransfers: $0.scheduledTransfers] }
    }
}

extension TransferDestination {
    var ownAccountID: String? {
        if case .ownAccount(let id) = self { return id }
        return nil
    }

    var beneficiaryID: String? {
        if case .beneficiary(let id) = self { return id }
        return nil
    }
}

extension TransferError {
    /// The server's stable codes that mean a domain refusal.
    private static let byCode: [String: TransferError] = [
        "insufficient_funds": .amount(.insufficientFunds),
        "over_limit": .amount(.overLimit),
        "invalid_amount": .amount(.notPositive),
        "same_account": .sameAccount,
        "unknown_account": .unknownAccount,
        "own_account": .ownAccount,
        "already_saved": .alreadySaved,
        "feature_disabled": .featureDisabled,
        "date_not_in_future": .dateNotInFuture,
    ]

    /// The server's stable codes become domain errors; anything else is the matching `AppError`.
    init(_ error: NetworkError) {
        if case .api(let status, let code) = error {
            if let known = Self.byCode[code] {
                self = known
                return
            }
            if status == 404 {
                self = .notFound
                return
            }
        }
        self = .failed(AppError(error))
    }
}
