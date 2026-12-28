import AppSecurity
import Core
import Foundation
import Observation

/// Screens pushed inside the Transfer tab (ADR-002).
public enum TransfersRoute: Hashable, Sendable {
    case summary
    case receipt
    case beneficiaries
    case scheduled
}

/// The Transfer tab's router: its path, its sheet and the models of its screens.
/// Built when the user signs in and dropped on sign-out.
@MainActor @Observable
public final class TransfersFlow {
    public var path: [TransfersRoute] = []
    public var isAddingBeneficiary = false
    public let transfer: TransferModel
    public let beneficiaries: BeneficiariesModel
    public let scheduled: ScheduledTransfersModel
    let flags: any FeatureFlags
    let masker: any AccountMasker

    public init(
        accounts: any AccountsRepository,
        transfers: any TransfersRepository,
        stepUp: any StepUpConfirming,
        flags: any FeatureFlags,
        masker: any AccountMasker,
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void
    ) {
        let transfer = TransferModel(
            accounts: accounts, transfers: transfers, stepUp: stepUp, flags: flags, pace: pace,
            onSessionExpired: onSessionExpired
        )
        self.transfer = transfer
        beneficiaries = BeneficiariesModel(transfers: transfers, stepUp: stepUp, pace: pace) { await transfer.load() }
        scheduled = ScheduledTransfersModel(transfers: transfers, pace: pace)
        self.flags = flags
        self.masker = masker
    }

    /// "Continue" on the form: the summary, if the form is valid.
    public func review(locale: Locale) {
        if transfer.review(locale: locale) { path.append(.summary) }
    }

    /// True while the "sending" screen covers the tab: while the transfer is on its way and for a
    /// short hold after it succeeds, so the screen never flashes by on a fast network.
    public var showsProcessing: Bool { transfer.isSending || isHoldingProcessing }
    private var isHoldingProcessing = false

    /// "Confirm and send" on the summary: Face ID, the send, then the receipt behind the "sending"
    /// screen, which fades out once the receipt is in place.
    public func send(reason: String, hold: Duration = .milliseconds(1200)) async {
        await transfer.confirm(reason: reason)
        guard transfer.receipt != nil || transfer.scheduled != nil else { return }
        isHoldingProcessing = true
        try? await Task.sleep(for: hold)
        showResult()
        isHoldingProcessing = false
    }

    /// After a successful send or schedule.
    public func showResult() {
        if transfer.scheduled != nil {
            path = [.scheduled]
            transfer.startOver()
        } else if transfer.receipt != nil {
            path.append(.receipt)
        }
    }

    /// "Done" on the receipt.
    public func finish() {
        transfer.startOver()
        path = []
    }
}
