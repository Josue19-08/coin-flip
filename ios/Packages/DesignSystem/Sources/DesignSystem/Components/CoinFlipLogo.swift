import SwiftUI

/// The Coin Flip logo: the mark (two curves forming a "C"), its coin and the wordmark.
///
/// The mark is a template vector, so it takes `foreground` (light on dark screens, dark on light
/// ones); the coin keeps its own colours. With `animated`, the logo settles in and the coin flips
/// once, then it rests. With `flipsOnce`, the logo is on screen from the start and only the coin
/// flips, once. Reduce Motion turns every movement off.
public struct CoinFlipLogo: View {
    private let height: CGFloat
    private let foreground: Color
    private let showsWordmark: Bool
    private let animated: Bool
    private let flipsOnce: Bool
    /// Set by `CoinFlipLoader`, which drives the coin itself.
    private let externalTurns: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false
    @State private var coinTurns = 0.0

    /// Where the coin sits inside the mark, as fractions of the mark (from the app icon artwork).
    private enum Coin {
        static let center = CGPoint(x: 0.5219, y: 0.4867)
        static let size = CGSize(width: 0.5701, height: 0.4238)
    }

    private static let markAspectRatio: CGFloat = 549 / 564
    /// Lets the screen show the resting logo for a moment before the coin turns.
    private static let flipDelay: Duration = .milliseconds(250)

    public init(
        height: CGFloat = 30,
        foreground: Color = .ink,
        showsWordmark: Bool = true,
        animated: Bool = false,
        flipsOnce: Bool = false
    ) {
        self.height = height
        self.foreground = foreground
        self.showsWordmark = showsWordmark
        self.animated = animated
        self.flipsOnce = flipsOnce
        externalTurns = nil
    }

    /// A still logo whose coin is turned `coinTurns` times; animating that value flips it.
    init(height: CGFloat, foreground: Color, showsWordmark: Bool, coinTurns: Double) {
        self.height = height
        self.foreground = foreground
        self.showsWordmark = showsWordmark
        animated = false
        flipsOnce = false
        externalTurns = coinTurns
    }

    public var body: some View {
        HStack(spacing: height * 0.32) {
            mark
            if showsWordmark {
                Text(verbatim: "coin flip")
                    .font(.display(height * 0.78, relativeTo: .title2))
                    .foregroundStyle(foreground)
                    .opacity(isMoving && !settled ? 0 : 1)
                    .offset(x: isMoving && !settled ? -6 : 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Coin Flip"))
        .accessibilityAddTraits(.isHeader)
        .task(id: animated || flipsOnce) { await runAnimation() }
    }

    private var mark: some View {
        let width = height * Self.markAspectRatio
        return ZStack(alignment: .topLeading) {
            Image("LogoMark", bundle: .module)
                .resizable()
                .renderingMode(.template)
                .foregroundStyle(foreground)
                .frame(width: width, height: height)
                .opacity(isMoving && !settled ? 0 : 1)
                .scaleEffect(isMoving && !settled ? 0.9 : 1)
            Image("LogoCoin", bundle: .module)
                .resizable()
                .frame(width: width * Coin.size.width, height: height * Coin.size.height)
                // A coin flipping over its long axis, slightly tilted like the artwork.
                .rotation3DEffect(
                    .degrees((externalTurns ?? coinTurns) * 360),
                    axis: (x: 1, y: 0.35, z: 0),
                    perspective: 0.45
                )
                .position(x: width * Coin.center.x, y: height * Coin.center.y)
        }
        .frame(width: width, height: height)
    }

    private var isMoving: Bool { animated && !reduceMotion }

    private func runAnimation() async {
        if flipsOnce {
            settled = true
            guard !reduceMotion else { return }
            try? await Task.sleep(for: Self.flipDelay)
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 1.0, bounce: 0.25)) { coinTurns += 1 }
            return
        }
        guard isMoving else {
            settled = true
            return
        }
        withAnimation(.easeOut(duration: 0.45)) { settled = true }
        withAnimation(.spring(duration: 1.0, bounce: 0.25).delay(0.15)) { coinTurns += 1 }
    }
}

#Preview("Logo") {
    VStack(spacing: Spacing.large) {
        CoinFlipLogo(height: 34, foreground: .onHero, animated: true)
            .padding()
            .background(Color.hero)
        CoinFlipLogo(height: 30)
        CoinFlipLogo(height: 80, showsWordmark: false, animated: true)
    }
    .padding()
}
