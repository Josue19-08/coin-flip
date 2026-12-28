import AppSecurity
import Core
import Foundation
import Observation

/// Saved beneficiaries (RF-17, #36): list, add after Face ID, and remove.
@MainActor @Observable
public final class BeneficiariesModel {
    public private(set) var state: ViewState<[Beneficiary]> = .idle

    // MARK: New beneficiary sheet

    public var newName = ""
    public var newAccountNumber = ""
    public private(set) var isSaving = false
    public private(set) var saveError: FeedbackMessage?

    private let transfers: any TransfersRepository
    private let stepUp: any StepUpConfirming
    private let pace: LoadingPace
    private let onChange: @MainActor () async -> Void

    /// `onChange` lets the transfer form reload its list after an add or a removal.
    public init(
        transfers: any TransfersRepository,
        stepUp: any StepUpConfirming,
        pace: LoadingPace = .instant,
        onChange: @escaping @MainActor () async -> Void = {}
    ) {
        self.transfers = transfers
        self.stepUp = stepUp
        self.pace = pace
        self.onChange = onChange
    }

    /// "CF" and 12 digits, as the bank writes account numbers.
    public var canSave: Bool {
        !newName.trimmingCharacters(in: .whitespaces).isEmpty
            && newAccountNumber.uppercased().wholeMatch(of: /CF[0-9]{12}/) != nil && !isSaving
    }

    /// People whose name or account number contains `query`, ignoring case and accents.
    static func matching(_ query: String, in list: [Beneficiary]) -> [Beneficiary] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return list }
        return list.filter { person in
            [person.name, person.accountNumber].contains {
                $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    public func load() async {
        await load(holding: pace)
    }

    private func load(holding pace: LoadingPace) async {
        var shown = LoadingPace.instant
        if !state.isLoaded {
            state = .loading
            shown = pace
        }
        do {
            let list = try await shown.hold { try await transfers.beneficiaries() }
            state = list.isEmpty ? .empty : .loaded(list)
        } catch {
            state = .failed(FeedbackMessage(kind: .error, text: TransferModel.text(for: Self.transferError(error))))
        }
    }

    /// Saving a new person asks for Face ID first (mockup 13). Returns whether it was saved.
    @discardableResult
    public func save(reason: String) async -> Bool {
        guard canSave else { return false }
        saveError = nil
        guard await stepUp.confirm(reason: reason) == .confirmed else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            let name = newName.trimmingCharacters(in: .whitespaces)
            let number = newAccountNumber.uppercased()
            _ = try await pace.hold { try await transfers.addBeneficiary(name: name, accountNumber: number) }
            newName = ""
            newAccountNumber = ""
            // The save was already held: the reload behind the sheet adds no second wait.
            await load(holding: .instant)
            await onChange()
            return true
        } catch {
            saveError = FeedbackMessage(kind: .error, text: TransferModel.text(for: Self.transferError(error)))
            return false
        }
    }

    public func remove(_ beneficiary: Beneficiary) async {
        do {
            try await transfers.removeBeneficiary(id: beneficiary.id)
            await load()
            await onChange()
        } catch {
            state = .failed(FeedbackMessage(kind: .error, text: TransferModel.text(for: Self.transferError(error))))
        }
    }

    public func cancelNew() {
        newName = ""
        newAccountNumber = ""
        saveError = nil
    }

    private static func transferError(_ error: any Error) -> TransferError {
        error as? TransferError ?? .failed(error as? AppError ?? .unexpected)
    }
}

/// Scheduled transfers (RF-09, #40). Only reachable while the flag is on; the server checks too.
@MainActor @Observable
public final class ScheduledTransfersModel {
    public private(set) var state: ViewState<[ScheduledTransfer]> = .idle

    private let transfers: any TransfersRepository

    private let pace: LoadingPace

    public init(transfers: any TransfersRepository, pace: LoadingPace = .instant) {
        self.transfers = transfers
        self.pace = pace
    }

    public func load() async {
        var shown = LoadingPace.instant
        if !state.isLoaded {
            state = .loading
            shown = pace
        }
        do {
            let all = try await shown.hold { try await transfers.scheduledTransfers() }
            let list = all.sorted { $0.executeOn < $1.executeOn }
            state = list.isEmpty ? .empty : .loaded(list)
        } catch {
            let failure = error as? TransferError ?? .failed(error as? AppError ?? .unexpected)
            state = .failed(FeedbackMessage(kind: .error, text: TransferModel.text(for: failure)))
        }
    }
}
