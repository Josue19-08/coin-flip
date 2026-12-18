import Core
import DesignSystem
import SwiftUI

/// "09 · Tarjetas": the card drawn with the brand's coin, the temporary block switch and the
/// linked account. Blocking shows the system confirmation (mockup 10); any change needs step-up.
public struct CardsView: View {
    @Bindable private var model: CardsModel

    public init(model: CardsModel) {
        self.model = model
    }

    public var body: some View {
        Group {
            switch model.state {
            case .idle, .loading:
                CoinFlipLoader(size: 40).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .empty:
                ContentUnavailableView {
                    Label {
                        Text(LocalizedStringResource.cards("cards.empty"))
                    } icon: {
                        Image(systemName: "creditcard")
                    }
                }
            case .failed(let message):
                ContentUnavailableView {
                    Label {
                        Text(message.text)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                } actions: {
                    Button(LocalizedStringResource.cards("cards.retry")) { Task { await model.load() } }
                }
            case .loaded(let cards):
                List {
                    ForEach(cards) { card in
                        Section {
                            CardArt(card: card)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                        Section {
                            Toggle(
                                isOn: Binding(
                                    get: { card.blocked },
                                    set: { block in Task { await model.requestChange(card, block: block) } }
                                )
                            ) {
                                Text(LocalizedStringResource.cards("cards.block-switch"))
                            }
                            .disabled(model.changingCardID == card.id)
                        } header: {
                            Text(LocalizedStringResource.cards("cards.settings"))
                        } footer: {
                            if let error = model.changeError {
                                Text(error.text).foregroundStyle(Color.danger)
                            } else {
                                Text(LocalizedStringResource.cards("cards.footnote"))
                            }
                        }
                    }
                }
            }
        }
        .confirmationDialog(
            Text(LocalizedStringResource.cards("cards.confirm.title \(model.pendingBlock?.masked ?? "")")),
            isPresented: Binding(get: { model.pendingBlock != nil }, set: { if !$0 { model.pendingBlock = nil } }),
            titleVisibility: .visible
        ) {
            Button(LocalizedStringResource.cards("cards.confirm.block"), role: .destructive) {
                Task { await model.confirmPendingBlock() }
            }
            Button(LocalizedStringResource.cards("cards.confirm.cancel"), role: .cancel) { model.pendingBlock = nil }
        } message: {
            Text(LocalizedStringResource.cards("cards.confirm.message"))
        }
        .task { if model.state == .idle { await model.load() } }
        .refreshable { await model.load() }
    }
}

/// The card: dark, with the logo's coin and the masked number. Blocked cards show a lock.
struct CardArt: View {
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            HStack {
                CoinFlipLogo(height: 22, foreground: .onHero)
                Spacer()
                Text(LocalizedStringResource.cards("cards.debit"))
                    .font(.text(13, weight: .semibold))
            }
            Spacer()
            HStack {
                Text(verbatim: "•••• •••• •••• \(card.last4)")
                    .font(.display(20, relativeTo: .title3))
                    .monospacedDigit()
                Spacer()
                if card.blocked {
                    Label {
                        Text(LocalizedStringResource.cards("cards.blocked"))
                    } icon: {
                        Image(systemName: "lock.fill")
                    }
                    .font(.text(13, weight: .bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.danger, in: Capsule())
                }
            }
        }
        .foregroundStyle(Color.onHero)
        .padding(20)
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .background(Color.hero, in: RoundedRectangle(cornerRadius: 24))
        .opacity(card.blocked ? 0.85 : 1)
        .accessibilityElement(children: .combine)
    }
}
