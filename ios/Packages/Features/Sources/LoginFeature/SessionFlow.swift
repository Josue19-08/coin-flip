import AppSecurity
import Core
import Foundation
import Observation

/// Which part of the app the user sees. Always exactly one.
public enum AppRoute: Equatable, Sendable {
    /// Deciding where to go: the splash is on screen.
    case launching
    /// No session: welcome and sign-in screens.
    case loggedOut
    /// A session was saved on an earlier launch: it must be unlocked before use.
    case locked
    /// Signed in.
    case ready
}

/// Screens pushed on top of the welcome screen while logged out (ADR-002).
public enum LoggedOutRoute: Hashable, Sendable {
    case signIn
}

/// The root router (ADR-002): owns the session state and decides which screen shows.
@MainActor @Observable
public final class SessionFlow {
    public private(set) var route: AppRoute = .launching
    public var loggedOutPath: [LoggedOutRoute] = []
    /// The sign-in screen's model. Recreated each time, so nothing typed survives a sign-out.
    public private(set) var login: LoginViewModel?
    public private(set) var isUnlocking = false
    public private(set) var unlockError: FeedbackMessage?
    /// The sensor the locked screen offers. Read again each time the screen is shown.
    public private(set) var biometricKind: BiometricKind = .none

    private let store: any TokenStore
    private let refresher: SessionRefresher
    private let launchGuard: FirstLaunchGuard
    private let signIn: SignInUseCase
    private let device: any DeviceSecurity
    private let biometrics: any BiometricAuthenticating

    public init(
        store: any TokenStore,
        refresher: SessionRefresher,
        launchGuard: FirstLaunchGuard,
        signIn: SignInUseCase,
        device: any DeviceSecurity,
        biometrics: any BiometricAuthenticating
    ) {
        self.store = store
        self.refresher = refresher
        self.launchGuard = launchGuard
        self.signIn = signIn
        self.device = device
        self.biometrics = biometrics
    }

    /// Called once by the splash: picks the first real screen.
    public func start() async {
        try? await launchGuard.clearLeftoversIfFirstLaunch()
        let hasSession = (try? await store.refreshToken()) != nil
        biometricKind = biometrics.availableKind()
        route = hasSession ? .locked : .loggedOut
    }

    public func showSignIn() {
        login = LoginViewModel(signIn: signIn, device: device) { [weak self] in
            self?.didSignIn()
        }
        loggedOutPath = [.signIn]
    }

    /// Asks for Face ID (or Touch ID), then resumes the saved session with a fresh access token.
    ///
    /// Without biometrics the session resumes on the tap alone: the device passcode already guards
    /// the Keychain (ADR-010). The app PIN takes that place with the PIN story.
    public func unlock() async {
        guard !isUnlocking else { return }
        isUnlocking = true
        unlockError = nil
        defer { isUnlocking = false }
        biometricKind = biometrics.availableKind()
        if biometricKind != .none {
            let reason = String(localized: LocalizedStringResource.login("locked.reason"))
            switch await biometrics.authenticate(reason: reason, fallbackTitle: nil) {
            case .success:
                break
            case .cancelled, .fallback:
                return
            case .failed:
                unlockError = FeedbackMessage(kind: .error, text: .login("locked.biometrics-failed"))
                return
            }
        }
        do {
            _ = try await refresher.refreshedAccessToken()
            route = .ready
        } catch AppError.sessionExpired {
            await signOut()
        } catch let error as AppError {
            unlockError = error.feedback
        } catch {
            unlockError = AppError.unexpected.feedback
        }
    }

    /// Wipes the tokens and everything kept in memory, then shows the welcome screen.
    public func signOut() async {
        try? await store.clear()
        login = nil
        loggedOutPath = []
        unlockError = nil
        route = .loggedOut
    }

    private func didSignIn() {
        login = nil
        loggedOutPath = []
        route = .ready
    }
}
