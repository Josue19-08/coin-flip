import DesignSystem
import SwiftUI

@main
struct CoinFlipApp: App {
    @State private var root = CompositionRoot()

    init() {
        DesignSystem.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView(flow: root.sessionFlow)
                .integrityAlert(root.integrityNotice)
                .stepUpHost(root.stepUp)
                .privacyCover()
        }
    }
}
