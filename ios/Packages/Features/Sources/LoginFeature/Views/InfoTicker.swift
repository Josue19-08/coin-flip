import Core
import DesignSystem
import SwiftUI

/// One line at the bottom of the sign-in screen that rotates between "encrypted connection" and
/// the dollar's sample rate (RF-11). Without a rate it says so quietly; sign-in never waits for it.
struct InfoTicker: View {
    @Environment(ExchangeRateModel.self) private var rates: ExchangeRateModel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var index = 0

    private static let interval: Duration = .seconds(3.5)

    private enum Item: CaseIterable {
        case secure, dollar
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
        .task { await rates?.load() }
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
            if let rate = rates?.rate {
                dollar(rate)
            } else {
                Label {
                    Text(LocalizedStringResource.login("login.ticker.unavailable"))
                } icon: {
                    Image(systemName: "dollarsign.circle")
                }
            }
        }
    }

    private func dollar(_ rate: ExchangeRate) -> some View {
        HStack(spacing: 5) {
            Text(verbatim: "$")
                .font(.text(12, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 20, height: 20)
                .background(Color.soft, in: Circle())
            Text(LocalizedStringResource.login("login.ticker.usd")).foregroundStyle(Color.ink)
            Text(LocalizedStringResource.login("login.rate.buy"))
            Text(verbatim: amount(rate.buy)).font(.text(13, weight: .bold)).foregroundStyle(Color.ink)
            Text(verbatim: "·")
            Text(LocalizedStringResource.login("login.rate.sell"))
            Text(verbatim: amount(rate.sell)).font(.text(13, weight: .bold)).foregroundStyle(Color.ink)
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

    private func amount(_ value: Decimal) -> String {
        value.formatted(.number.precision(.fractionLength(2)).locale(locale))
    }

    private var accessibilitySummary: String {
        let secure = LocalizedStringResource.login("login.ticker.secure").string(in: locale)
        guard let rate = rates?.rate else {
            let unavailable = LocalizedStringResource.login("login.ticker.unavailable").string(in: locale)
            return "\(secure). \(unavailable)."
        }
        let usd = LocalizedStringResource.login("login.ticker.usd").string(in: locale)
        let buy = LocalizedStringResource.login("login.rate.buy").string(in: locale)
        let sell = LocalizedStringResource.login("login.rate.sell").string(in: locale)
        let sample = LocalizedStringResource.login("login.ticker.sample").string(in: locale)
        return "\(secure). \(usd): \(buy) \(amount(rate.buy)), \(sell) \(amount(rate.sell)) (\(sample))."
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
