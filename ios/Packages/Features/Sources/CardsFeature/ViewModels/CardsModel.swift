import AppSecurity
import Core
import Foundation
import Observation

/// The cards section (RF-13, #43, #44): list, and block or unblock after Face ID or the PIN.
@MainActor @Observable
public final class CardsModel {
    public private(set) var state: ViewState<[Card]> = .idle
    /// The card whose change waits for the confirmation dialog (mockup 10).
    public var pendingBlock: Card?
    public private(set) var changingCardID: String?
    public private(set) var changeError: FeedbackMessage?

    let masker: any AccountMasker
    private let cards: any CardsRepository
    private let stepUp: any StepUpConfirming
    private let pace: LoadingPace
    private let onSessionExpired: @MainActor () async -> Void

    public init(
        cards: any CardsRepository,
        masker: any AccountMasker,
        stepUp: any StepUpConfirming,
        pace: LoadingPace = .instant,
        onSessionExpired: @escaping @MainActor () async -> Void = {}
    ) {
        self.cards = cards
        self.masker = masker
        self.stepUp = stepUp
        self.pace = pace
        self.onSessionExpired = onSessionExpired
    }

    public func load() async {
        var shown = LoadingPace.instant
        if !state.isLoaded {
            state = .loading
            shown = pace
        }
        do {
            let list = try await shown.hold { try await cards.cards() }
            state = list.isEmpty ? .empty : .loaded(list)
        } catch AppError.sessionExpired {
            await onSessionExpired()
        } catch {
            state = .failed((error as? AppError ?? .unexpected).feedback)
        }
    }

    /// The switch was flipped: blocking asks first (dialog), unblocking goes straight to step-up.
    public func requestChange(_ card: Card, block: Bool) async {
        if block {
            pendingBlock = card
        } else {
            await change(card, block: false)
        }
    }

    /// "Block card" in the dialog.
    public func confirmPendingBlock() async {
        guard let card = pendingBlock else { return }
        pendingBlock = nil
        await change(card, block: true)
    }

    /// Never without Face ID or the PIN (acceptance criterion of #44).
    func change(_ card: Card, block: Bool) async {
        changeError = nil
        let reason = String(
            localized: LocalizedStringResource.cards(block ? "cards.reason.block" : "cards.reason.unblock"))
        guard await stepUp.confirm(reason: reason) == .confirmed else { return }
        changingCardID = card.id
        defer { changingCardID = nil }
        do {
            let updated = try await cards.setBlocked(block, cardID: card.id)
            if case .loaded(let list) = state {
                state = .loaded(list.map { $0.id == updated.id ? updated : $0 })
            }
        } catch AppError.sessionExpired {
            await onSessionExpired()
        } catch {
            changeError = (error as? AppError ?? .unexpected).feedback
        }
    }
}
