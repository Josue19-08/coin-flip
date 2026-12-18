import Core
import DesignSystem
import SwiftUI

/// What the quick panel's shortcuts do; the app decides, because they cross tabs (RF-12).
public struct QuickPanelActions {
    var transfer: () -> Void
    var toggleBalances: () -> Void
    var lockApp: () -> Void
    var history: () -> Void

    public init(
        transfer: @escaping () -> Void,
        toggleBalances: @escaping () -> Void,
        lockApp: @escaping () -> Void,
        history: @escaping () -> Void
    ) {
        self.transfer = transfer
        self.toggleBalances = toggleBalances
        self.lockApp = lockApp
        self.history = history
    }
}

extension View {
    /// Adds the draggable edge tab that opens the quick panel (mockup "Panel rápido").
    public func quickAccessPanel(balancesHidden: Bool, actions: QuickPanelActions) -> some View {
        modifier(QuickAccessModifier(balancesHidden: balancesHidden, actions: actions))
    }
}

/// The edge tab and the panel it opens.
///
/// Dragging the tab up or down moves it (the place is remembered); a tap or a swipe towards the
/// centre opens the panel. VoiceOver gets the same: the tab is a button, and swiping up or down
/// on it (adjustable) moves it.
struct QuickAccessModifier: ViewModifier {
    let balancesHidden: Bool
    let actions: QuickPanelActions

    @AppStorage("quickAccess.tabPosition") private var position = 0.55
    @State private var isOpen = false
    @State private var dragStart: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let positionRange = 0.15...0.85
    private static let tabSize = CGSize(width: 30, height: 92)

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                ZStack(alignment: .trailing) {
                    if isOpen {
                        Color.black.opacity(0.35)
                            .ignoresSafeArea()
                            .onTapGesture { setOpen(false) }
                            .accessibilityHidden(true)
                            .transition(.opacity)
                        QuickPanel(balancesHidden: balancesHidden, actions: actions) { setOpen(false) }
                            .frame(width: min(proxy.size.width * 0.86, 420))
                            .transition(.move(edge: .trailing))
                    } else {
                        tab(height: proxy.size.height)
                            .position(
                                x: proxy.size.width - Self.tabSize.width / 2,
                                y: proxy.size.height * position
                            )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
        }
    }

    private func tab(height: CGFloat) -> some View {
        Image(systemName: "chevron.left")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.ink)
            .frame(width: Self.tabSize.width, height: Self.tabSize.height)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16)
                    .fill(Color.surface)
                    .shadow(color: .black.opacity(0.15), radius: 8, x: -2)
            )
            .contentShape(Rectangle())
            .onTapGesture { setOpen(true) }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        let start = dragStart ?? position
                        dragStart = start
                        guard abs(value.translation.height) > abs(value.translation.width) else { return }
                        position = Self.clamped(start + value.translation.height / max(height, 1))
                    }
                    .onEnded { value in
                        dragStart = nil
                        if value.translation.width < -40, abs(value.translation.width) > abs(value.translation.height) {
                            setOpen(true)
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringResource.accounts("quick.tab")))
            .accessibilityHint(Text(LocalizedStringResource.accounts("quick.tab.hint")))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { setOpen(true) }
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: position = Self.clamped(position - 0.1)
                case .decrement: position = Self.clamped(position + 0.1)
                @unknown default: break
                }
            }
    }

    static func clamped(_ value: Double) -> Double {
        min(max(value, positionRange.lowerBound), positionRange.upperBound)
    }

    private func setOpen(_ open: Bool) {
        withAnimation(reduceMotion ? .none : .spring(duration: 0.35)) { isOpen = open }
    }
}

/// "Panel rápido": the dollar rate, a small converter and four shortcuts.
struct QuickPanel: View {
    let balancesHidden: Bool
    let actions: QuickPanelActions
    let onClose: () -> Void

    @Environment(ExchangeRateModel.self) private var rates: ExchangeRateModel?
    @Environment(\.locale) private var locale
    @State private var fromDollars = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                Text(LocalizedStringResource.accounts("quick.title"))
                    .font(.display(26, relativeTo: .title))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                rateCard
                if let rate = rates?.rate { converter(rate) }
                Text(LocalizedStringResource.accounts("quick.actions"))
                    .font(.text(17, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                shortcuts
                Text(LocalizedStringResource.accounts("quick.hint"))
                    .font(.text(13))
                    .foregroundStyle(Color.muted)
            }
            .padding(Spacing.large)
        }
        .frame(maxHeight: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: 32)
                .fill(Color.surface)
                .ignoresSafeArea()
        )
        .overlay(alignment: .leading) { closeTab }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .task { await rates?.load() }
    }

    private var closeTab: some View {
        Button(action: onClose) {
            Image(systemName: "chevron.right")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 30, height: 92)
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16).fill(Color.surface)
                )
        }
        .offset(x: -30)
        .accessibilityLabel(Text(LocalizedStringResource.accounts("quick.close")))
    }

    @ViewBuilder private var rateCard: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            HStack {
                Text(LocalizedStringResource.accounts("quick.rate.title"))
                    .font(.text(16, weight: .semibold))
                Spacer()
                if let rate = rates?.rate {
                    Label {
                        Text(verbatim: "\(number(rate.changePercent, digits: 1))%")
                    } icon: {
                        Image(systemName: rate.changePercent >= 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                            .font(.system(size: 10))
                    }
                    .font(.text(13, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.soft, in: Capsule())
                }
            }
            if let rate = rates?.rate {
                HStack(alignment: .top) {
                    price(.accounts("quick.rate.buy"), rate.buy)
                    Spacer()
                    price(.accounts("quick.rate.sell"), rate.sell)
                    Spacer()
                }
                Text(LocalizedStringResource.accounts("quick.rate.footnote"))
                    .font(.text(12))
                    .foregroundStyle(Color.onHero.opacity(0.7))
            } else if rates?.isUnavailable ?? true {
                Text(LocalizedStringResource.accounts("quick.rate.unavailable"))
                    .font(.text(14))
                    .foregroundStyle(Color.onHero.opacity(0.75))
            } else {
                CoinFlipLoader(size: 28, foreground: .onHero)
                    .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(Color.onHero)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.hero, in: RoundedRectangle(cornerRadius: Radius.card))
        .accessibilityElement(children: .combine)
    }

    private func price(_ title: LocalizedStringResource, _ value: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.text(14)).opacity(0.8)
            Text(verbatim: number(value, digits: 2))
                .font(.display(28, relativeTo: .title))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }

    /// $100 at the buy rate, or 100,000 local at the sell rate; the button swaps them.
    private func converter(_ rate: ExchangeRate) -> some View {
        let localName = String(localized: LocalizedStringResource.accounts("quick.local-currency"))
        let dollars = Decimal(100)
        let local = Decimal(100_000)
        let usd: (Decimal) -> String = { "\($0.formatted(.currency(code: "USD").locale(locale))) USD" }
        let lines =
            fromDollars
            ? (usd(dollars), "≈ \(number(rate.local(fromUSD: dollars), digits: 2)) \(localName)")
            : ("\(number(local, digits: 2)) \(localName)", "≈ \(usd(rate.usd(fromLocal: local)))")
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: lines.0).font(.text(18, weight: .bold)).foregroundStyle(Color.ink)
                Text(verbatim: lines.1).font(.text(14)).foregroundStyle(Color.muted)
            }
            .monospacedDigit()
            .accessibilityElement(children: .combine)
            Spacer()
            Button {
                fromDollars.toggle()
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 48, height: 48)
                    .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field))
                    .overlay(RoundedRectangle(cornerRadius: Radius.field).strokeBorder(Color.line))
            }
            .accessibilityLabel(Text(LocalizedStringResource.accounts("quick.converter.swap")))
        }
        .padding(18)
        .background(Color.soft, in: RoundedRectangle(cornerRadius: Radius.card))
    }

    private var shortcuts: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            tile("arrow.left.arrow.right", .accounts("quick.transfer"), highlighted: true, action: actions.transfer)
            tile(
                balancesHidden ? "eye" : "eye.slash",
                .accounts(balancesHidden ? "quick.show-balances" : "quick.hide-balances"),
                action: actions.toggleBalances
            )
            tile("lock", .accounts("quick.lock"), action: actions.lockApp)
            tile("clock", .accounts("quick.history"), action: actions.history)
        }
    }

    private func tile(
        _ systemImage: String, _ title: LocalizedStringResource, highlighted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            onClose()
            action()
        } label: {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                Image(systemName: systemImage).font(.system(size: 20, weight: .medium))
                Text(title).font(.text(16, weight: .semibold)).multilineTextAlignment(.leading)
            }
            .foregroundStyle(highlighted ? Color.onAccent : Color.ink)
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .padding(16)
            .background(highlighted ? Color.accent : Color.soft, in: RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
    }

    private func number(_ value: Decimal, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }
}
