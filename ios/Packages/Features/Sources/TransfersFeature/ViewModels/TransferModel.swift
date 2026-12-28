import AppSecurity
import Core
import Foundation
import Observation

/// The transfer form, its summary and the send (RF-05, #37).
///
/// The idempotency key is made when the user confirms and kept until the transfer succeeds, so
/// "Try again" after a failure reuses it and can never move the money twice (#38).
@MainActor @Observable
public final class TransferModel {
    // MARK: Data

    public private(set) var accounts: [Account] = []
    public private(set) var beneficiaries: [Beneficiary] = []
    public private(set) var isLoading = false
    public private(set) var loadError: FeedbackMessage?

    // MARK: Form

    public var fromAccountID: String?
    public var destination: TransferDestination?
    public var amountText = ""
    public var note = ""
    /// Only offered while the `scheduledTransfers` flag is on.
    public var isScheduled = false
    public var scheduledDay = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    public private(set) var formError: FeedbackMessage?

    // MARK: Summary and send

    /// Set by `review` once the form is valid: what the summary screen shows.
    public private(set) var request: TransferRequest?
    public private(set) var isSending = false
    public private(set) var sendError: FeedbackMessage?
    public private(set) var receipt: TransferReceipt?
    public private(set) var scheduled: ScheduledTransfer?
    /// The confirmed transfer whose key every retry reuses.
    private var pendingIntent: TransferIntent?

    public static let quickAmounts: [Decimal] = [50, 100, 250, 500]

    private let accountsRepository: any AccountsRepository
    private let transfers: any TransfersRepository
    private let send: SendTransferUseCase
    private let stepUp: any StepUpConfirming
    private let flags: any FeatureFlags
    private let pace: LoadingPace
    private let onSessionExpired: @MainActor () async -> Void

    public init(
        accounts: any AccountsRepository,
        transfers: any TransfersRepository,
        send: SendTransferUseCase? = nil,
        stepUp: any StepUpConfirming,
        flags: any FeatureFlags,
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) {
        accountsRepository = accounts
        self.transfers = transfers
        self.send = send ?? SendTransferUseCase(repository: transfers)
        self.stepUp = stepUp
        self.flags = flags
        self.pace = pace
        self.onSessionExpired = onSessionExpired
    }

    public var canSchedule: Bool { flags.isEnabled(.scheduledTransfers) }

    public var fromAccount: Account? { accounts.first { $0.id == fromAccountID } }

    /// Own accounts other than the source: they can receive too.
    public var otherAccounts: [Account] { accounts.filter { $0.id != fromAccountID } }

    public var destinationName: String? {
        switch destination {
        case .ownAccount(let id): accounts.first { $0.id == id }?.name
        case .beneficiary(let id): beneficiaries.first { $0.id == id }?.name
        case nil: nil
        }
    }

    /// The destination's full number; screens show only its last four digits.
    public var destinationNumber: String? {
        switch destination {
        case .ownAccount(let id): accounts.first { $0.id == id }?.number
        case .beneficiary(let id): beneficiaries.first { $0.id == id }?.accountNumber
        case nil: nil
        }
    }

    // MARK: Actions

    public func load() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            // Only the first load shows the coin, so only that one is held.
            let shown = accounts.isEmpty ? pace : .instant
            let (loadedAccounts, loadedBeneficiaries) = try await shown.hold { [accountsRepository, transfers] in
                async let accounts = accountsRepository.accounts()
                async let beneficiaries = transfers.beneficiaries()
                return try await (accounts, beneficiaries)
            }
            accounts = loadedAccounts
            beneficiaries = loadedBeneficiaries
            if fromAccountID == nil { fromAccountID = accounts.first?.id }
        } catch {
            await handle(error) { self.loadError = $0 }
        }
    }

    public func setAmount(_ amount: Decimal, locale: Locale) {
        amountText = amount.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
    }

    /// Checks the form and, if it is valid, prepares the summary. Returns whether it did.
    @discardableResult
    public func review(locale: Locale) -> Bool {
        formError = nil
        guard let from = fromAccount else { return false }
        guard let destination else {
            formError = FeedbackMessage(kind: .error, text: .transfers("transfer.error.no-destination"))
            return false
        }
        do {
            let amount = try AmountRules.parse(amountText, locale: locale)
            try AmountRules.validate(amount, available: from.balance)
            let trimmedNote = note.trimmingCharacters(in: .whitespaces)
            request = TransferRequest(
                fromAccountID: from.id, destination: destination, amount: amount,
                note: trimmedNote.isEmpty ? nil : trimmedNote
            )
            pendingIntent = nil
            sendError = nil
            return true
        } catch {
            formError = FeedbackMessage(kind: .error, text: Self.text(for: .amount(error)))
            return false
        }
    }

    /// "Confirm and send": Face ID (or the PIN), then the transfer or the scheduling.
    public func confirm(reason: String) async {
        guard let request, !isSending else { return }
        sendError = nil
        switch await stepUp.confirm(reason: reason) {
        case .confirmed: break
        case .cancelled, .lockedOut: return
        }
        isSending = true
        defer { isSending = false }
        let started = ContinuousClock.now
        do {
            if isScheduled, canSchedule {
                scheduled = try await transfers.schedule(request, on: scheduledDay)
            } else {
                let intent = pendingIntent ?? TransferIntent(request: request)
                pendingIntent = intent
                receipt = try await send.execute(intent)
                pendingIntent = nil
            }
        } catch {
            // A success keeps the sending screen up in `TransfersFlow.send`; a failure does it here.
            await pace.pause(since: started)
            await handle(error) { self.sendError = $0 }
        }
    }

    /// After "Done" on the receipt: a clean form for the next transfer.
    public func startOver() {
        destination = nil
        amountText = ""
        note = ""
        isScheduled = false
        request = nil
        receipt = nil
        scheduled = nil
        pendingIntent = nil
        sendError = nil
        formError = nil
    }

    private func handle(_ error: any Error, show: (FeedbackMessage) -> Void) async {
        let failure = error as? TransferError ?? .failed(error as? AppError ?? .unexpected)
        if failure == .failed(.sessionExpired) {
            await onSessionExpired()
            return
        }
        show(FeedbackMessage(kind: .error, text: Self.text(for: failure)))
    }

    private static let messageKeys: [TransferError: String.LocalizationValue] = [
        .amount(.empty): "amount.error.empty",
        .amount(.invalidFormat): "amount.error.format",
        .amount(.notPositive): "amount.error.not-positive",
        .amount(.tooManyDecimals): "amount.error.decimals",
        .amount(.overLimit): "amount.error.limit",
        .amount(.insufficientFunds): "amount.error.funds",
        .sameAccount: "transfer.error.same-account",
        .notFound: "transfer.error.not-found",
        .unknownAccount: "beneficiary.error.unknown",
        .ownAccount: "beneficiary.error.own",
        .alreadySaved: "beneficiary.error.saved",
        .featureDisabled: "scheduled.error.disabled",
        .dateNotInFuture: "scheduled.error.date",
    ]

    static func text(for error: TransferError) -> LocalizedStringResource {
        if case .failed(let appError) = error { return appError.feedback.text }
        return messageKeys[error].map { .transfers($0) } ?? AppError.unexpected.feedback.text
    }
}
