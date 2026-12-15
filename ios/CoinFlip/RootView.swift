import LoginFeature
import SwiftUI

/// Shows the screen that matches the session state (ADR-002: one root router).
struct RootView: View {
    let flow: SessionFlow

    var body: some View {
        Group {
            switch flow.route {
            case .launching:
                SplashView(flow: flow)
            case .loggedOut:
                LoggedOutView(flow: flow)
            case .locked:
                LockedView(flow: flow)
            case .ready:
                SignedInPlaceholderView(flow: flow)
            }
        }
        .animation(.default, value: flow.route)
    }
}
