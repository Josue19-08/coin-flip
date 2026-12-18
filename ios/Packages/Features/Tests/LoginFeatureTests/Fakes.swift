import AppSecurity
import Core
import Foundation

@testable import LoginFeature

struct FakeDevice: DeviceSecurity {
    var passcode = true
    func hasPasscode() -> Bool { passcode }
}

/// Answers sign-in with a fixed result and remembers what it received.
actor FakeAuth: AuthRepository {
    private let result: Result<AuthTokens, SignInError>
    private(set) var received: [Credentials] = []

    init(_ result: Result<AuthTokens, SignInError> = .success(.sample)) {
        self.result = result
    }

    func signIn(_ credentials: Credentials) async throws -> AuthTokens {
        received.append(credentials)
        return try result.get()
    }
}

/// Answers every prompt with a fixed outcome and counts the prompts.
actor FakeBiometrics: BiometricAuthenticating {
    let kind: BiometricKind
    let outcome: BiometricOutcome
    private(set) var prompts = 0

    init(kind: BiometricKind = .faceID, outcome: BiometricOutcome = .success) {
        self.kind = kind
        self.outcome = outcome
    }

    nonisolated func availableKind() -> BiometricKind { kind }

    func authenticate(reason: String, fallbackTitle: String?) async -> BiometricOutcome {
        prompts += 1
        return outcome
    }
}

struct FakeProfiles: ProfileRepository {
    var result: Result<UserProfile, AppError> = .success(UserProfile(displayName: "Alex Demo"))
    func profile(accessToken: String) async throws -> UserProfile { try result.get() }
}

/// A clock the test moves by hand.
final class FakeTime: TimeSource, @unchecked Sendable {
    var current = Date(timeIntervalSince1970: 1_800_000_000)
    func now() -> Date { current }
    func advance(_ seconds: TimeInterval) { current += seconds }
}

/// Records public block requests; `result` decides the answer.
actor FakeCardBlocker: PublicCardBlocking {
    private(set) var requests: [(String, String)] = []
    private let tooMany: Bool

    init(tooMany: Bool = false) {
        self.tooMany = tooMany
    }

    func blockCard(username: String, last4: String) async throws {
        requests.append((username, last4))
        if tooMany { throw PublicBlockError.tooManyAttempts }
    }
}

struct FakeRefresh: AccessTokenRefreshing {
    var result: Result<AuthTokens, AppError> = .success(.sample)
    func refreshTokens(using refreshToken: String) async throws -> AuthTokens { try result.get() }
}

extension AuthTokens {
    static let sample = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)
}

@MainActor
struct FlowHarness {
    let store: SessionTokenStore
    /// The face in front of the phone: what reading the vault key's Face ID copy does.
    let faceID: InMemoryBiometricKeyStore
    /// A new `UserDefaults` suite per test, like a new install.
    let suite = "LoginFeatureTests.\(UUID().uuidString)"
    let flow: SessionFlow
    let pins: PinStore
    let time: FakeTime

    init(
        auth: FakeAuth = FakeAuth(),
        refresh: FakeRefresh = FakeRefresh(),
        device: FakeDevice = FakeDevice(),
        biometrics: FakeBiometrics = FakeBiometrics(),
        profiles: FakeProfiles = FakeProfiles(),
        pins: PinStore = PinStore(secrets: InMemorySecretStore(), iterations: 1_000),
        time: FakeTime = FakeTime(),
        cardBlocker: FakeCardBlocker = FakeCardBlocker(),
        launchedBefore: Bool = true
    ) {
        if launchedBefore {
            UserDefaults(suiteName: suite)?.set(true, forKey: "app.coinflip.hasLaunchedBefore")
        }
        self.pins = pins
        self.time = time
        let face: InMemoryBiometricKeyStore.Face =
            switch biometrics.outcome {
            case .success: .match
            case .cancelled, .fallback: .cancel
            case .failed: .noMatch
            }
        faceID = InMemoryBiometricKeyStore(face: face)
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: faceID)
        self.store = store
        flow = SessionFlow(
            store: store,
            refresher: SessionRefresher(store: store, remote: refresh),
            launchGuard: FirstLaunchGuard(store: store, pins: pins, suiteName: suite),
            signIn: SignInUseCase(auth: auth, session: store),
            device: device,
            biometrics: biometrics,
            profiles: profiles,
            pins: pins,
            cardBlocker: cardBlocker,
            time: time
        )
    }
}

/// A flow started with a saved session, a saved name and a PIN (unless told otherwise).
@MainActor
func savedSession(
    _ harness: FlowHarness = FlowHarness(),
    name: String? = "Alex Demo",
    pin: String? = "408215"
) async throws -> FlowHarness {
    try await harness.store.startSession(.sample, username: "alex.demo")
    if let name { try await harness.store.saveProfile(UserProfile(displayName: name)) }
    if let pin { try await harness.pins.create(pin, protecting: await harness.store.currentKey()) }
    // Like a relaunch: the vault is saved but locked until Face ID or the PIN opens it.
    await harness.store.lock()
    await harness.flow.start()
    return harness
}
