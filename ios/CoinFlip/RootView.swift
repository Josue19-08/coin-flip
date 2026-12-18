import AccountsFeature
import CardsFeature
import Core
import LoginFeature
import SwiftUI
import TransfersFeature

/// Shows the screen that matches the session state (ADR-002: one root router), and feeds the
/// auto-lock: foreground changes, touches and a periodic idle check.
struct RootView: View {
    let root: CompositionRoot
    private var flow: SessionFlow { root.sessionFlow }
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
                SignedInView(
                    accounts: root.makeAccountsFlow(), cards: root.makeCardsModel(),
                    transfers: root.makeTransfersFlow(), flow: flow
                )
            }
        }
        .animation(.default, value: flow.route)
        // Sees every touch without taking it from buttons or scroll views.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in flow.userDidInteract() })
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                flow.didReturnToForeground()
                if flow.route == .ready { Task { await root.flags.refresh() } }
            } else {
                flow.didLeaveForeground()
            }
        }
        .task(id: flow.route) {
            guard flow.route == .ready else { return }
            await root.flags.refresh()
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
    @State private var cards: CardsModel
    @State private var transfers: TransfersFlow
    let flow: SessionFlow

    init(
        accounts: @autoclosure () -> AccountsFlow,
        cards: @autoclosure () -> CardsModel,
        transfers: @autoclosure () -> TransfersFlow,
        flow: SessionFlow
    ) {
        _accounts = State(initialValue: accounts())
        _cards = State(initialValue: cards())
        _transfers = State(initialValue: transfers())
        self.flow = flow
    }

    var body: some View {
        TabView {
            AccountsTab(flow: accounts) { CardsView(model: cards) }
            TransfersTab(flow: transfers)
            SignedInPlaceholderView(flow: flow)
        }
    }
}
