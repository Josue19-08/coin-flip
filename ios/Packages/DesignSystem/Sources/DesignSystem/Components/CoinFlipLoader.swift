import SwiftUI

/// The app's loading indicator: the logo's coin flipping for as long as something is on its way.
/// Used instead of a system spinner. With Reduce Motion the logo stays still; VoiceOver hears
/// "Loading" either way.
public struct CoinFlipLoader: View {
    private let size: CGFloat
    private let foreground: Color
    private let showsWordmark: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turns = 0.0

    /// `foreground` colours the "C" and the wordmark; the coin keeps its own colours.
    /// `showsWordmark` adds "coin flip" beside the mark, for full-screen loading.
    public init(size: CGFloat = 28, foreground: Color = .ink, showsWordmark: Bool = false) {
        self.size = size
        self.foreground = foreground
        self.showsWordmark = showsWordmark
    }

    public var body: some View {
        CoinFlipLogo(height: size, foreground: foreground, showsWordmark: showsWordmark, coinTurns: turns)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("common.loading", bundle: .module))
            .accessibilityRemoveTraits(.isHeader)
            .task {
                guard !reduceMotion else { return }
                // One full flip every 0.9 s, forever, while the loader is on screen.
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { turns = 1 }
            }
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
