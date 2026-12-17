import AccountsFeature
import LoginFeature
import SwiftUI

/// Shows the screen that matches the session state (ADR-002: one root router), and feeds the
/// auto-lock: foreground changes, touches and a periodic idle check.
struct RootView: View {
    let flow: SessionFlow
    /// Builds the signed-in tabs' models, once per session.
    let makeAccounts: () -> AccountsFlow
    @Environment(\.scenePhase) private var scenePhase

    private static let idleCheckInterval: Duration = .seconds(10)

    var body: some View {
        Group {
            switch flow.route {
            case .launching:
                SplashView(flow: flow)
            case .loggedOut:
                LoggedOutView(flow: flow)
            case .creatingPin:
                if let model = flow.pinCreation {
                    CreatePinView(model: model)
                }
            case .ready:
                SignedInView(accounts: makeAccounts(), flow: flow)
            }
        }
        .animation(.default, value: flow.route)
        // Sees every touch without taking it from buttons or scroll views.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in flow.userDidInteract() })
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                flow.didReturnToForeground()
            } else {
                flow.didLeaveForeground()
            }
        }
        .task(id: flow.route) {
            guard flow.route == .ready else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.idleCheckInterval)
                flow.checkIdle()
            }
        }
    }
}

/// The tabs once signed in. Its models live as long as this view, which leaves on sign-out or lock.
private struct SignedInView: View {
    @State private var accounts: AccountsFlow
    let flow: SessionFlow

    init(accounts: @autoclosure () -> AccountsFlow, flow: SessionFlow) {
        _accounts = State(initialValue: accounts())
        self.flow = flow
    }

    var body: some View {
        TabView {
            AccountsTab(flow: accounts)
            SignedInPlaceholderView(flow: flow)
        }
    }
}
