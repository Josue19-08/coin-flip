import DesignSystem
import SwiftUI

@main
struct CoinFlipApp: App {
    private let root = CompositionRoot()

    init() {
        DesignSystem.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView(root: root)
        }
    }
}
