import AccountsFeature
import CardsFeature
import Core
import LoginFeature
import SettingsFeature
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
        .environment(root.rates)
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
    @State private var tab = AppTab.home
    /// "Hide balances" in the quick panel; resets with the session.
    @State private var balancesHidden = false
    let flow: SessionFlow

    enum AppTab: Hashable {
        case home, accounts, transfers, settings
    }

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
        TabView(selection: $tab) {
            HomeTab(
                flow: accounts, greetingName: flow.profile?.firstName,
                actions: HomeActions(
                    transfer: { tab = .transfers },
                    accounts: { tab = .accounts },
                    history: {
                        tab = .accounts
                        accounts.showHistory()
                    }
                )
            ).tag(AppTab.home)
            AccountsTab(flow: accounts) { CardsView(model: cards) }.tag(AppTab.accounts)
            TransfersTab(flow: transfers).tag(AppTab.transfers)
            SettingsTab(
                profile: flow.profile, biometricKind: flow.biometricKind, hasPin: flow.hasPin,
                onSignOut: { await flow.signOut() },
                onForgetDevice: { await flow.forgetDevice() }
            ).tag(AppTab.settings)
        }
        // Only views marked `.privacySensitive()` (the balances) are hidden.
        .redacted(reason: balancesHidden ? .privacy : [])
        .quickAccessPanel(
            balancesHidden: balancesHidden,
            actions: QuickPanelActions(
                transfer: { tab = .transfers },
                toggleBalances: { balancesHidden.toggle() },
                lockApp: { flow.lock() },
                history: {
                    tab = .accounts
                    accounts.showHistory()
                }
            )
        )
    }
}
