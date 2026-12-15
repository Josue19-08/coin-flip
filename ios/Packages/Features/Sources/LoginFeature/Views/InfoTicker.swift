import DesignSystem
import SwiftUI

/// One line at the bottom of the sign-in screen that rotates through: encrypted connection,
/// dollar rate and euro rate. The rates are sample values and say so.
struct InfoTicker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0

    private static let interval: Duration = .seconds(3.5)

    private enum Item: CaseIterable {
        case secure, dollar, euro
    }

    var body: some View {
        ZStack {
            ForEach(Array(Item.allCases.enumerated()), id: \.offset) { offset, item in
                if offset == index {
                    line(item)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .asymmetric(
                                    insertion: .move(edge: .bottom).combined(with: .opacity),
                                    removal: .move(edge: .top).combined(with: .opacity)
                                )
                        )
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24)
        .clipped()
        .font(.text(13))
        .foregroundStyle(Color.muted)
        // VoiceOver reads every item at once instead of chasing the rotation.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilitySummary))
        .task { await rotate() }
    }

    @ViewBuilder private func line(_ item: Item) -> some View {
        switch item {
        case .secure:
            Label {
                Text(LocalizedStringResource.login("login.ticker.secure"))
            } icon: {
                Image(systemName: "checkmark.shield")
            }
        case .dollar:
            rate(symbol: "$", name: .login("login.ticker.usd"), buy: "512.40", sell: "518.90")
        case .euro:
            rate(symbol: "€", name: .login("login.ticker.eur"), buy: "556.10", sell: "571.30")
        }
    }

    private func rate(symbol: String, name: LocalizedStringResource, buy: String, sell: String) -> some View {
        HStack(spacing: 5) {
            Text(verbatim: symbol)
                .font(.text(12, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 20, height: 20)
                .background(Color.soft, in: Circle())
            Text(name).foregroundStyle(Color.ink)
            Text(LocalizedStringResource.login("login.rate.buy"))
            Text(verbatim: buy).font(.text(13, weight: .bold)).foregroundStyle(Color.ink)
            Text(verbatim: "·")
            Text(LocalizedStringResource.login("login.rate.sell"))
            Text(verbatim: sell).font(.text(13, weight: .bold)).foregroundStyle(Color.ink)
            Text(LocalizedStringResource.login("login.ticker.sample"))
                .font(.text(11, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.soft, in: Capsule())
                .fixedSize()
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var accessibilitySummary: String {
        let secure = String(localized: LocalizedStringResource.login("login.ticker.secure"))
        let usd = String(localized: LocalizedStringResource.login("login.ticker.usd"))
        let eur = String(localized: LocalizedStringResource.login("login.ticker.eur"))
        let buy = String(localized: LocalizedStringResource.login("login.rate.buy"))
        let sell = String(localized: LocalizedStringResource.login("login.rate.sell"))
        let sample = String(localized: LocalizedStringResource.login("login.ticker.sample"))
        return "\(secure). \(usd): \(buy) 512.40, \(sell) 518.90. \(eur): \(buy) 556.10, \(sell) 571.30 (\(sample))."
    }

    private func rotate() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: Self.interval)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.45)) {
                index = (index + 1) % Item.allCases.count
            }
        }
    }
}
