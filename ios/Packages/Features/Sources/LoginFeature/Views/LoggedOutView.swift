import SwiftUI

/// Welcome screen with the sign-in screen pushed on top, driven by `SessionFlow.loggedOutPath`.
public struct LoggedOutView: View {
    @Bindable private var flow: SessionFlow

    public init(flow: SessionFlow) {
        self.flow = flow
    }

    public var body: some View {
        NavigationStack(path: $flow.loggedOutPath) {
            WelcomeView { flow.showSignIn() }
                .navigationDestination(for: LoggedOutRoute.self) { route in
                    switch route {
                    case .signIn:
                        if let login = flow.login {
                            LoginView(model: login)
                        }
                    case .unlock:
                        UnlockView(flow: flow)
                    case .blockCard:
                        if let model = flow.blockCard {
                            BlockCardView(
                                model: model,
                                onSignIn: { flow.showSignIn() },
                                onClose: { flow.closeBlockCard() }
                            )
                        }
                    case .pin:
                        if let model = flow.pinUnlock {
                            PinEntryView(flow: flow, model: model)
                        }
                    }
                }
        }
    }
}
