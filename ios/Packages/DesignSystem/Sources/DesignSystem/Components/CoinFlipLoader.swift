import SwiftUI

/// The app's loading indicator: the logo's coin flipping for as long as something is on its way.
/// Used instead of a system spinner. With Reduce Motion the logo stays still; VoiceOver hears
/// "Loading" either way.
public struct CoinFlipLoader: View {
    private let size: CGFloat
    private let foreground: Color
    private let showsWordmark: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the loader appeared: the coin starts flat and then flips.
    @State private var start = Date()

    /// Seconds for one full flip of the coin.
    private static let flipDuration = 0.9

    /// `foreground` colours the "C" and the wordmark; the coin keeps its own colours.
    /// `showsWordmark` adds "coin flip" beside the mark, for full-screen loading.
    public init(size: CGFloat = 28, foreground: Color = .ink, showsWordmark: Bool = false) {
        self.size = size
        self.foreground = foreground
        self.showsWordmark = showsWordmark
    }

    public var body: some View {
        // A clock redraws the coin every frame with its angle for that moment, so the flip keeps
        // going wherever the loader sits (a transition, a sheet, a screen that is still appearing).
        TimelineView(.animation(paused: reduceMotion)) { context in
            CoinFlipLogo(
                height: size, foreground: foreground, showsWordmark: showsWordmark,
                coinTurns: reduceMotion ? 0 : Self.turns(at: context.date, since: start)
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("common.loading", bundle: .module))
        .accessibilityRemoveTraits(.isHeader)
    }

    /// How far into the current flip `date` is, from 0 to just under 1, counting from `start`.
    static func turns(at date: Date, since start: Date) -> Double {
        max(0, date.timeIntervalSince(start)).truncatingRemainder(dividingBy: flipDuration) / flipDuration
    }
}

#Preview("Loader") {
    HStack(spacing: 30) {
        CoinFlipLoader()
        CoinFlipLoader(size: 22, foreground: .onHero)
            .padding()
            .background(Color.hero)
        CoinFlipLoader(size: 56)
    }
}
