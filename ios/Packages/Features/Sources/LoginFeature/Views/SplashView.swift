import DesignSystem
import SwiftUI

/// Shown while the app decides where to go (`AppRoute.launching`).
public struct SplashView: View {
    private let flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        ZStack {
            Color.hero.ignoresSafeArea()
            BrandMark(foreground: .onHero)
        }
        .task { await flow.start() }
    }
}
