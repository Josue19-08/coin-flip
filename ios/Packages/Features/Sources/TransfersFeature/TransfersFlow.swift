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

    public init(
        accounts: any AccountsRepository,
        transfers: any TransfersRepository,
        stepUp: any StepUpConfirming,
        flags: any FeatureFlags,
        onSessionExpired: @escaping @MainActor () async -> Void
    ) {
        let transfer = TransferModel(
            accounts: accounts, transfers: transfers, stepUp: stepUp, flags: flags, onSessionExpired: onSessionExpired
        )
        self.transfer = transfer
        beneficiaries = BeneficiariesModel(transfers: transfers, stepUp: stepUp) { await transfer.load() }
        scheduled = ScheduledTransfersModel(transfers: transfers)
        self.flags = flags
    }

    /// "Continue" on the form: the summary, if the form is valid.
    public func review(locale: Locale) {
        if transfer.review(locale: locale) { path.append(.summary) }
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
