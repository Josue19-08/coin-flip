import Core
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
            RootView(root: root)
                .integrityAlert(root.integrityNotice)
                .stepUpHost(root.stepUp)
                .privacyCover()
                // The whole app reads its language from here, so a change in Settings (or the
                // "ES"/"EN" button) shows at once, with no restart.
                .environment(\.locale, root.preferences.locale)
                .environment(root.preferences)
        }
    }
}
