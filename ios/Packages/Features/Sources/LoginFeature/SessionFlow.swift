import AppSecurity
import Core
import Foundation
import Observation

/// Which part of the app the user sees. Always exactly one.
public enum AppRoute: Equatable, Sendable {
    /// Deciding where to go: the splash is on screen.
    case launching
    /// Not inside the app: welcome, sign-in and Face ID unlock screens.
    case loggedOut
    /// Signed in.
    case ready
}

/// Screens pushed on top of the welcome screen while logged out (ADR-002).
public enum LoggedOutRoute: Hashable, Sendable {
    case signIn
    /// The Face ID step, opened from the sign-in screen when a session is saved.
    case unlock
}

/// The root router (ADR-002): owns the session state and decides which screen shows.
///
/// With a saved session the app opens on the sign-in screen, which offers Face ID next to the
/// password. Face ID opens the unlock screen, whose prompt starts at once; signing in with a
/// password replaces the saved session.
@MainActor @Observable
public final class SessionFlow {
    public private(set) var route: AppRoute = .launching
    public var loggedOutPath: [LoggedOutRoute] = []
    /// The sign-in screen's model. Recreated each time, so nothing typed survives a sign-out.
    public private(set) var login: LoginViewModel?
    /// `true` while a session from an earlier sign-in is kept in the Keychain.
    public private(set) var hasSavedSession = false
    public private(set) var isUnlocking = false
    /// Set when the last Face ID attempt did not get in; the unlock screen then offers a way out.
    public private(set) var unlockAttemptFailed = false
    public private(set) var unlockError: FeedbackMessage?
    /// The sensor on this device. Read again before each use.
    public private(set) var biometricKind: BiometricKind = .none
    /// Who is signed in, kept from the last time the server said so. Used in greetings.
    public private(set) var profile: UserProfile?

    private let store: any TokenStore
    private let refresher: SessionRefresher
    private let launchGuard: FirstLaunchGuard
    private let signIn: SignInUseCase
    private let device: any DeviceSecurity
    private let biometrics: any BiometricAuthenticating
    private let profiles: any ProfileRepository

    public init(
        store: any TokenStore,
        refresher: SessionRefresher,
        launchGuard: FirstLaunchGuard,
        signIn: SignInUseCase,
        device: any DeviceSecurity,
        biometrics: any BiometricAuthenticating,
        profiles: any ProfileRepository
    ) {
        self.store = store
        self.refresher = refresher
        self.launchGuard = launchGuard
        self.signIn = signIn
        self.device = device
        self.biometrics = biometrics
        self.profiles = profiles
    }

    /// Called once by the splash: the welcome screen, or the sign-in screen if a session is saved.
    public func start() async {
        try? await launchGuard.clearLeftoversIfFirstLaunch()
        hasSavedSession = (try? await store.refreshToken()) != nil
        profile = hasSavedSession ? try? await store.profile() : nil
        route = .loggedOut
        if hasSavedSession { showSignIn() }
    }

    public func showSignIn() {
        biometricKind = biometrics.availableKind()
        login = LoginViewModel(
            signIn: signIn,
            device: device,
            greetingName: hasSavedSession ? profile?.firstName : nil,
            biometricKind: hasSavedSession ? biometricKind : .none,
            onUseBiometrics: { [weak self] in self?.showUnlock() },
            onSignedIn: { [weak self] in self?.didSignIn() }
        )
        loggedOutPath = [.signIn]
    }

    /// The Face ID button on the sign-in screen.
    func showUnlock() {
        guard hasSavedSession else { return }
        unlockAttemptFailed = false
        unlockError = nil
        loggedOutPath = [.signIn, .unlock]
    }

    /// "Back" on the unlock screen.
    public func leaveUnlock() {
        loggedOutPath = [.signIn]
    }

    /// Asks for Face ID (or Touch ID), then resumes the saved session with a fresh access token.
    public func unlock() async {
        guard hasSavedSession, !isUnlocking else { return }
        isUnlocking = true
        unlockAttemptFailed = false
        unlockError = nil
        defer { isUnlocking = false }
        biometricKind = biometrics.availableKind()
        guard biometricKind != .none else {
            unlockAttemptFailed = true
            return
        }
        let reason = String(localized: LocalizedStringResource.login("locked.reason"))
        switch await biometrics.authenticate(reason: reason, fallbackTitle: nil) {
        case .success:
            break
        case .cancelled, .fallback:
            unlockAttemptFailed = true
            return
        case .failed:
            unlockAttemptFailed = true
            unlockError = FeedbackMessage(kind: .error, text: .login("locked.biometrics-failed"))
            return
        }
        do {
            _ = try await refresher.refreshedAccessToken()
            enterApp()
            Task { await refreshProfile() }
        } catch AppError.sessionExpired {
            await signOut()
        } catch let error as AppError {
            unlockAttemptFailed = true
            unlockError = error.feedback
        } catch {
            unlockAttemptFailed = true
            unlockError = AppError.unexpected.feedback
        }
    }

    /// Wipes the tokens and everything kept in memory, then shows the welcome screen.
    public func signOut() async {
        try? await store.clear()
        login = nil
        loggedOutPath = []
        unlockError = nil
        unlockAttemptFailed = false
        profile = nil
        hasSavedSession = false
        route = .loggedOut
    }

    /// Asks the server who is signed in and keeps the answer for the next greeting.
    /// A failure is ignored: the greeting simply has no name.
    func refreshProfile() async {
        guard let accessToken = await store.accessToken(),
            let fresh = try? await profiles.profile(accessToken: accessToken)
        else { return }
        profile = fresh
        try? await store.saveProfile(fresh)
    }

    private func didSignIn() {
        hasSavedSession = true
        enterApp()
        Task { await refreshProfile() }
    }

    private func enterApp() {
        login = nil
        loggedOutPath = []
        unlockAttemptFailed = false
        route = .ready
    }
}
