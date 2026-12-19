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

/// Which screen edge holds the quick panel's tab. The user picks it in Settings.
public enum QuickAccessEdge: String, CaseIterable, Sendable {
    case leading, trailing

    /// The `@AppStorage` key shared by the panel and Settings.
    public static let storageKey = "quickAccess.edge"
}

/// The edge tab and the panel it opens.
///
/// There is one tab: it slides out with the panel and back, keeping the height the user chose.
/// Dragging it up or down moves it (the place is remembered); a tap, or a swipe towards the
/// centre, opens the panel, and a swipe back closes it. The drag is measured on the screen, not
/// on the tab, because the tab itself moves under the finger. VoiceOver: the tab is a button,
/// and swiping up or down on it (adjustable) moves it.
struct QuickAccessModifier: ViewModifier {
    let balancesHidden: Bool
    let actions: QuickPanelActions

    @AppStorage("quickAccess.tabPosition") private var position = 0.55
    @AppStorage(QuickAccessEdge.storageKey) private var edge = QuickAccessEdge.trailing
    @State private var isOpen = false
    @State private var dragStart: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let positionRange = 0.15...0.85
    static let tabSize = CGSize(width: 32, height: 104)

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                let panelWidth = min(proxy.size.width * 0.86, 420)
                ZStack(alignment: edge == .trailing ? .trailing : .leading) {
                    if isOpen {
                        Color.black.opacity(0.35)
                            .ignoresSafeArea()
                            .onTapGesture { setOpen(false) }
                            .accessibilityHidden(true)
                            .transition(.opacity)
                        QuickPanel(balancesHidden: balancesHidden, edge: edge, actions: actions) { setOpen(false) }
                            .frame(width: panelWidth)
                            .transition(.move(edge: edge == .trailing ? .trailing : .leading))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge == .trailing ? .trailing : .leading)

                tab(height: proxy.size.height)
                    .position(x: tabX(width: proxy.size.width, panelWidth: panelWidth), y: proxy.size.height * position)
            }
        }
    }

    /// At the screen edge when closed; at the panel's inner edge when open.
    private func tabX(width: CGFloat, panelWidth: CGFloat) -> CGFloat {
        let half = Self.tabSize.width / 2
        let inset = isOpen ? panelWidth : 0
        return edge == .trailing ? width - inset - half : inset + half
    }

    /// Towards the centre of the screen: negative on the right edge, positive on the left.
    private var inward: CGFloat { edge == .trailing ? -1 : 1 }

    private func tab(height: CGFloat) -> some View {
        QuickAccessTab(edge: edge, isOpen: isOpen)
            .contentShape(Rectangle())
            .onTapGesture { setOpen(!isOpen) }
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStart ?? position
                        dragStart = start
                        guard !isOpen, abs(value.translation.height) > abs(value.translation.width) else { return }
                        position = Self.clamped(start + value.translation.height / max(height, 1))
                    }
                    .onEnded { value in
                        dragStart = nil
                        let sideways = value.translation.width * inward
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        if sideways > 40 { setOpen(true) } else if sideways < -40 { setOpen(false) }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringResource.accounts(isOpen ? "quick.close" : "quick.tab")))
            .accessibilityHint(Text(LocalizedStringResource.accounts("quick.tab.hint")))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { setOpen(!isOpen) }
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
        withAnimation(reduceMotion ? .none : .spring(duration: 0.38, bounce: 0.12)) { isOpen = open }
    }
}

/// The tab itself (dashboard mockup): dark, rounded towards the centre, the lime "$" between two
/// blue marks; open, it shows a chevron that points back to the edge.
struct QuickAccessTab: View {
    let edge: QuickAccessEdge
    let isOpen: Bool

    var body: some View {
        VStack(spacing: 8) {
            if isOpen {
                Image(systemName: edge == .trailing ? "chevron.right" : "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.accent)
            } else {
                Capsule().fill(Color.info).frame(width: 3, height: 18)
                Text(verbatim: "$")
                    .font(.text(20, weight: .bold))
                    .foregroundStyle(Color.accent)
                Capsule().fill(Color.info).frame(width: 3, height: 18)
            }
        }
        .frame(width: QuickAccessModifier.tabSize.width, height: QuickAccessModifier.tabSize.height)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: edge == .trailing ? 16 : 0,
                bottomLeadingRadius: edge == .trailing ? 16 : 0,
                bottomTrailingRadius: edge == .leading ? 16 : 0,
                topTrailingRadius: edge == .leading ? 16 : 0,
                style: .continuous
            )
            .fill(Color.hero)
            .shadow(color: .black.opacity(0.2), radius: 10, x: edge == .trailing ? -2 : 2)
        )
        .accessibilityHidden(true)
    }
}

/// "Panel rápido": the dollar rate, a small converter and four shortcuts.
struct QuickPanel: View {
    let balancesHidden: Bool
    let edge: QuickAccessEdge
    let actions: QuickPanelActions
    let onClose: () -> Void

    @Environment(ExchangeRateModel.self) private var rates: ExchangeRateModel?
    @Environment(\.locale) private var locale
    @State private var fromDollars = true
    @State private var amountText = "1"
    @FocusState private var amountFocused: Bool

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
            UnevenRoundedRectangle(
                topLeadingRadius: edge == .trailing ? 32 : 0,
                bottomLeadingRadius: edge == .trailing ? 32 : 0,
                bottomTrailingRadius: edge == .leading ? 32 : 0,
                topTrailingRadius: edge == .leading ? 32 : 0,
                style: .continuous
            )
            .fill(Color.surface)
            .ignoresSafeArea()
        )
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .task { await rates?.load() }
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
            Text(verbatim: "\(CurrencyConverter.colon.symbol)\(number(value, digits: 2))")
                .font(.display(28, relativeTo: .title))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }

    /// Type an amount (one dollar by default) and see it in the other currency. It only shows the
    /// figure: nothing is exchanged. The button swaps which currency is typed.
    private func converter(_ rate: ExchangeRate) -> some View {
        let source = fromDollars ? CurrencyConverter.dollar : CurrencyConverter.colon
        let target = fromDollars ? CurrencyConverter.colon : CurrencyConverter.dollar
        let result = CurrencyConverter.convert(amountText, fromDollars: fromDollars, rate: rate, locale: locale)
        return HStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.extraSmall) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: source.symbol)
                        .font(.text(22, weight: .bold))
                        .foregroundStyle(Color.ink)
                    TextField(text: $amountText, prompt: Text(verbatim: "1")) {
                        Text(LocalizedStringResource.accounts("quick.converter.amount \(source.code)"))
                    }
                    .font(.text(22, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .keyboardType(.decimalPad)
                    .focused($amountFocused)
                    .fixedSize()
                    .onChange(of: amountText) { _, text in
                        if text.count > 12 { amountText = String(text.prefix(12)) }
                    }
                    Text(verbatim: source.code)
                        .font(.text(15, weight: .semibold))
                        .foregroundStyle(Color.muted)
                }
                Text(verbatim: "≈ \(target.symbol)\(result.map { number($0, digits: 2) } ?? "—") \(target.code)")
                    .font(.text(15))
                    .foregroundStyle(Color.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: result)
            }
            .monospacedDigit()
            Spacer(minLength: 0)
            swapButton
        }
        .padding(18)
        .background(Color.soft, in: RoundedRectangle(cornerRadius: Radius.card))
        .contentShape(Rectangle())
        .onTapGesture { amountFocused = true }
    }

    /// Swaps the typed currency, or closes the keyboard while the amount is being typed.
    private var swapButton: some View {
        Button {
            if amountFocused {
                amountFocused = false
            } else {
                withAnimation(.snappy) { fromDollars.toggle() }
                amountText = "1"
            }
        } label: {
            Image(systemName: amountFocused ? "checkmark" : "arrow.up.arrow.down")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 48, height: 48)
                .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field))
                .overlay(RoundedRectangle(cornerRadius: Radius.field).strokeBorder(Color.line))
        }
        .accessibilityLabel(
            Text(LocalizedStringResource.accounts(amountFocused ? "quick.converter.done" : "quick.converter.swap")))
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
