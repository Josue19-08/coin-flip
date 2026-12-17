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
    /// Signed in for the first time on this device: the app PIN must be created first (ADR-011).
    case creatingPin
    /// Signed in.
    case ready
}

/// Screens pushed on top of the welcome screen while logged out (ADR-002).
public enum LoggedOutRoute: Hashable, Sendable {
    case signIn
    /// The Face ID step, opened from the sign-in screen when a session is saved.
    case unlock
    /// The PIN keypad, offered when Face ID does not get in.
    case pin
}

/// The root router (ADR-002): owns the session state and decides which screen shows.
///
/// With a saved session the app opens on the sign-in screen, which offers Face ID next to the
/// password. Face ID opens the unlock screen, whose prompt starts at once; signing in with a
/// password replaces the saved session. Inside the app it locks again after 30 s in the background
/// or 5 min without a touch; three wrong PINs wipe the session.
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
    /// Face ID or the PIN passed and the session is being opened with the server.
    public private(set) var isOpeningSession = false
    /// The sensor on this device. Read again before each use.
    public private(set) var biometricKind: BiometricKind = .none
    /// Who is signed in, kept from the last time the server said so. Used in greetings.
    public private(set) var profile: UserProfile?
    /// Whether this device has an app PIN.
    public private(set) var hasPin = false
    /// The PIN creation screen's model while `route == .creatingPin`.
    public private(set) var pinCreation: CreatePinModel?
    /// The PIN keypad's model while `.pin` is on screen.
    public private(set) var pinUnlock: PinUnlockModel?

    static let backgroundLockDelay: TimeInterval = 30
    static let idleLockDelay: TimeInterval = 5 * 60

    private let store: SessionTokenStore
    private let refresher: SessionRefresher
    private let launchGuard: FirstLaunchGuard
    private let signIn: SignInUseCase
    private let device: any DeviceSecurity
    private let biometrics: any BiometricAuthenticating
    private let profiles: any ProfileRepository
    private let pins: PinStore
    private let time: any TimeSource
    private var backgroundedAt: Date?
    private var lastInteraction: Date

    public init(
        store: SessionTokenStore,
        refresher: SessionRefresher,
        launchGuard: FirstLaunchGuard,
        signIn: SignInUseCase,
        device: any DeviceSecurity,
        biometrics: any BiometricAuthenticating,
        profiles: any ProfileRepository,
        pins: PinStore,
        time: any TimeSource = SystemTimeSource()
    ) {
        self.store = store
        self.refresher = refresher
        self.launchGuard = launchGuard
        self.signIn = signIn
        self.device = device
        self.biometrics = biometrics
        self.profiles = profiles
        self.pins = pins
        self.time = time
        lastInteraction = time.now()
    }

    /// Called once by the splash: the welcome screen, or the sign-in screen if a session is saved.
    public func start() async {
        try? await launchGuard.clearLeftoversIfFirstLaunch()
        hasSavedSession = (try? await store.hasSession()) ?? false
        profile = hasSavedSession ? try? await store.profile() : nil
        hasPin = (try? await pins.hasPin()) ?? false
        route = .loggedOut
        if hasSavedSession { showSignIn() }
    }

    /// `notice` is shown on the sign-in screen, e.g. after a lockout.
    public func showSignIn(notice: FeedbackMessage? = nil) {
        biometricKind = biometrics.availableKind()
        login = LoginViewModel(
            signIn: signIn,
            device: device,
            greetingName: hasSavedSession ? profile?.firstName : nil,
            biometricKind: hasSavedSession ? biometricKind : .none,
            onUseBiometrics: { [weak self] in self?.showUnlock() },
            onSignedIn: { [weak self] in await self?.didSignIn() }
        )
        login?.show(notice)
        loggedOutPath = [.signIn]
    }

    /// The Face ID button on the sign-in screen.
    func showUnlock() {
        guard hasSavedSession else { return }
        pinUnlock = nil
        unlockAttemptFailed = false
        unlockError = nil
        loggedOutPath = [.signIn, .unlock]
    }

    /// "Back" on the unlock screen, "Cancel" on the PIN keypad.
    public func leaveUnlock() {
        pinUnlock = nil
        loggedOutPath = [.signIn]
    }

    /// "Use PIN instead": the keypad replaces the Face ID step.
    public func showPinEntry() {
        guard hasSavedSession, hasPin else { return }
        pinUnlock = PinUnlockModel(
            pins: pins,
            biometricKind: biometrics.availableKind(),
            onCorrect: { [weak self] pin in await self?.openWithPin(pin) },
            onLockedOut: { [weak self] in await self?.lockOut() },
            onUseBiometrics: { [weak self] in self?.showUnlock() }
        )
        loggedOutPath = [.signIn, .pin]
    }

    /// "Forgot your PIN?": forgets this iPhone, so the password and a new PIN are needed.
    public func forgotPin() async {
        await forgetDevice()
        showSignIn()
    }

    /// Asks for Face ID by reading the vault key's biometric copy (ADR-013), then resumes the
    /// saved session with a fresh access token.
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
        switch await store.unlockWithBiometrics(reason: reason) {
        case .unlocked:
            break
        case .cancelled:
            unlockAttemptFailed = true
            return
        case .failed:
            unlockAttemptFailed = true
            unlockError = FeedbackMessage(kind: .error, text: .login("locked.biometrics-failed"))
            return
        case .invalidated:
            // A face was added or removed in Settings: the saved session can no longer be opened.
            await forgetDevice()
            showSignIn(notice: FeedbackMessage(kind: .info, text: .login("locked.biometrics-changed")))
            return
        }
        if let failure = await resumeSession() {
            unlockAttemptFailed = true
            unlockError = failure
        }
    }

    /// The right PIN opens the vault with the key it keeps. A PIN that keeps no key (made before
    /// ADR-013) or a key that no longer fits means the password is needed.
    func openWithPin(_ pin: String) async -> FeedbackMessage? {
        guard let key = try? await pins.vaultKey(unlockedBy: pin), (try? await store.unlock(withKey: key)) != nil
        else {
            await forgetDevice()
            showSignIn(notice: AppError.sessionExpired.feedback)
            return nil
        }
        return await resumeSession()
    }

    /// After Face ID or the PIN: gets a fresh access token and enters. Returns why it could not.
    func resumeSession() async -> FeedbackMessage? {
        isOpeningSession = true
        defer { isOpeningSession = false }
        do {
            _ = try await refresher.refreshedAccessToken()
            enterApp()
            Task { await refreshProfile() }
            return nil
        } catch AppError.sessionExpired {
            // The server no longer knows this session (it expired, or the mock restarted).
            await sessionDidExpire()
            return nil
        } catch let error as AppError {
            return error.feedback
        } catch {
            return AppError.unexpected.feedback
        }
    }

    /// The third wrong PIN (here or in a step-up confirmation): everything local goes, and the
    /// sign-in screen says why.
    public func lockOut() async {
        await forgetDevice()
        showSignIn(notice: FeedbackMessage(kind: .error, text: .login("pin.locked-out")))
    }

    /// A request found the session over (the refresh token was refused): back to sign-in, saying why.
    public func sessionDidExpire() async {
        await forgetDevice()
        showSignIn(notice: AppError.sessionExpired.feedback)
    }

    // MARK: Auto-lock

    /// The app left the foreground (inactive or background).
    public func didLeaveForeground() {
        guard route == .ready, backgroundedAt == nil else { return }
        backgroundedAt = time.now()
    }

    /// The app is active again: locks if it stayed away 30 s or more.
    public func didReturnToForeground() {
        defer {
            backgroundedAt = nil
            lastInteraction = time.now()
        }
        guard route == .ready, let backgroundedAt else { return }
        if time.now().timeIntervalSince(backgroundedAt) >= Self.backgroundLockDelay { lock() }
    }

    /// Any touch inside the app.
    public func userDidInteract() {
        lastInteraction = time.now()
    }

    /// Called every few seconds while signed in: locks after 5 min without a touch.
    public func checkIdle() {
        guard route == .ready else { return }
        if time.now().timeIntervalSince(lastInteraction) >= Self.idleLockDelay { lock() }
    }

    /// Back to the sign-in screen; the saved session stays for Face ID or the PIN.
    func lock() {
        Task { await store.lock() }
        pinUnlock = nil
        unlockError = nil
        route = .loggedOut
        showSignIn()
    }

    /// "Sign out": ends the session but keeps the account remembered on this iPhone (ADR-013).
    /// The vault key, the access token and loaded data go; Face ID and the PIN still open it.
    public func signOut() async {
        await store.lock()
        pinCreation = nil
        pinUnlock = nil
        unlockError = nil
        unlockAttemptFailed = false
        route = .loggedOut
        showSignIn()
    }

    /// "Forget this iPhone", a lockout or a refused session: wipes the vault, both key copies,
    /// the PIN and the profile, then shows the welcome screen.
    public func forgetDevice() async {
        try? await store.clear()
        try? await pins.remove()
        hasPin = false
        pinCreation = nil
        pinUnlock = nil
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

    /// A password sign-in may be someone else: the old PIN goes and a new one is created.
    /// A password sign-in. The remembered account keeps its PIN and Face ID (ADR-013); another
    /// account started a new vault, so it needs its own PIN.
    private func didSignIn() async {
        hasSavedSession = true
        let keptKeys = await store.lastSignInKeptKeys
        hasPin = keptKeys ? ((try? await pins.hasPin()) ?? false) : false
        enterApp()
        Task { await refreshProfile() }
    }

    private func enterApp() {
        login = nil
        pinUnlock = nil
        loggedOutPath = []
        unlockAttemptFailed = false
        lastInteraction = time.now()
        if hasPin {
            route = .ready
        } else {
            let store = store
            pinCreation = CreatePinModel(
                pins: pins,
                vaultKey: { await store.currentKey() },
                onCreated: { [weak self] in self?.didCreatePin() }
            )
            route = .creatingPin
        }
    }

    private func didCreatePin() {
        hasPin = true
        pinCreation = nil
        lastInteraction = time.now()
        route = .ready
    }
}
