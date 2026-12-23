import Core
import DesignSystem
import SwiftUI

/// "09 · Tarjetas": the card drawn with the brand's coin, the temporary block switch and the
/// linked account. Blocking shows the system confirmation (mockup 10); any change needs step-up.
public struct CardsView: View {
    @Bindable private var model: CardsModel
    @State private var selectedID: Card.ID?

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
                loaded(cards)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background.ignoresSafeArea())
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

    /// "Card settings" for the card on screen: the temporary block and what confirms it.
    @ViewBuilder private func settings(for current: Card) -> some View {
        GroupHeader(.cards("cards.settings"))
            .padding(.horizontal, Spacing.medium)
            .padding(.top, Spacing.small)
        GroupCard {
            Toggle(
                isOn: Binding(
                    get: { current.blocked },
                    set: { block in Task { await model.requestChange(current, block: block) } }
                )
            ) {
                Text(LocalizedStringResource.cards("cards.block-switch"))
                    .font(.text(17))
                    .foregroundStyle(Color.ink)
                    // Shrinks a little before a long word breaks in two.
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            .tint(Color.hero)
            .disabled(model.changingCardID == current.id)
            .padding(.vertical, 14)
        }
        .padding(.horizontal, Spacing.medium)
        Group {
            if let error = model.changeError {
                Text(error.text).foregroundStyle(Color.danger)
            } else {
                Text(LocalizedStringResource.cards("cards.footnote")).foregroundStyle(Color.muted)
            }
        }
        .font(.text(14))
        .padding(.horizontal, Spacing.large)
    }

    /// The cards side by side (swipe between them), the dots, and the settings of the one shown.
    private func loaded(_ cards: [Card]) -> some View {
        let current = cards.first { $0.id == selectedID } ?? cards[0]
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                TabView(selection: Binding(get: { current.id }, set: { selectedID = $0 })) {
                    ForEach(cards) { card in
                        CardArt(card: card, maskedNumber: model.masker.maskedCardNumber(card.last4))
                            .padding(.horizontal, Spacing.medium)
                            .tag(card.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 216)
                if cards.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(cards) { card in
                            Circle()
                                .fill(card.id == current.id ? Color.ink : Color.line)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                }
                settings(for: current)
            }
            .padding(.vertical, Spacing.small)
        }
    }
}

/// The card: dark, with the logo's coin and the masked number. Blocked cards show a lock.
struct CardArt: View {
    let card: Card
    let maskedNumber: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            HStack {
                CoinFlipLogo(height: 22, foreground: .onHero)
                Spacer()
                Text(LocalizedStringResource.cards("cards.debit"))
                    .font(.text(13, weight: .semibold))
            }
            Spacer()
            // Above the coin: white digits on lime cannot be read.
            Text(verbatim: maskedNumber)
                .font(.display(20, relativeTo: .title3))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            HStack {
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
            .frame(height: 40)
        }
        .foregroundStyle(Color.onHero)
        // The card keeps its shape, so its texts stop growing before they collide.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(20)
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .background {
            // The brand's lime coin, cut by the card's corner as in the mockup.
            ZStack(alignment: .bottomTrailing) {
                Color.hero
                Circle()
                    .fill(Color.accent)
                    .frame(width: 170, height: 170)
                    .offset(x: -24, y: 86)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .saturation(card.blocked ? 0 : 1)
        .opacity(card.blocked ? 0.85 : 1)
        .accessibilityElement(children: .combine)
    }
}
