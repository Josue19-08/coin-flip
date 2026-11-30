import SwiftUI

@main
struct CoinFlipApp: App {
    private let root = CompositionRoot()

    var body: some Scene {
        WindowGroup {
            RootView(root: root)
        }
    }
}
