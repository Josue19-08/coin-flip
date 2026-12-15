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

struct FakeRefresh: AccessTokenRefreshing {
    var result: Result<AuthTokens, AppError> = .success(.sample)
    func refreshTokens(using refreshToken: String) async throws -> AuthTokens { try result.get() }
}

extension AuthTokens {
    static let sample = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)
}

@MainActor
struct FlowHarness {
    let store = SessionTokenStore(secrets: InMemorySecretStore())
    /// A new `UserDefaults` suite per test, like a new install.
    let suite = "LoginFeatureTests.\(UUID().uuidString)"
    let flow: SessionFlow

    init(
        auth: FakeAuth = FakeAuth(),
        refresh: FakeRefresh = FakeRefresh(),
        device: FakeDevice = FakeDevice(),
        biometrics: FakeBiometrics = FakeBiometrics(),
        profiles: FakeProfiles = FakeProfiles(),
        launchedBefore: Bool = true
    ) {
        if launchedBefore {
            UserDefaults(suiteName: suite)?.set(true, forKey: "app.coinflip.hasLaunchedBefore")
        }
        flow = SessionFlow(
            store: store,
            refresher: SessionRefresher(store: store, remote: refresh),
            launchGuard: FirstLaunchGuard(store: store, suiteName: suite),
            signIn: SignInUseCase(auth: auth, session: store),
            device: device,
            biometrics: biometrics,
            profiles: profiles
        )
    }
}
