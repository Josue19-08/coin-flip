import AccountsFeature
import AppSecurity
import CardsFeature
import Core
import DesignSystem
import Foundation
import LoginFeature
import Networking
import SettingsFeature
import TransfersFeature

/// The only place that knows every module. It builds the dependencies and connects them.
@MainActor
struct CompositionRoot {
    /// Modules wired into the app.
    let moduleNames: [String] = [
        CoreInfo.moduleName,
        NetworkingInfo.moduleName,
        AppSecurityInfo.moduleName,
        DesignSystemInfo.moduleName,
        LoginFeatureInfo.moduleName,
        AccountsFeatureInfo.moduleName,
        TransfersFeatureInfo.moduleName,
        CardsFeatureInfo.moduleName,
        SettingsFeatureInfo.moduleName,
    ]

    let sessionFlow: SessionFlow
    let integrityNotice: IntegrityNotice
    /// Handed to every feature that needs a confirmation before a sensitive action (E2-06).
    let stepUp: StepUpController

    init() {
        #if DEBUG
            // Xcode is always attached while developing; only release builds report a debugger.
            integrityNotice = IntegrityNotice(checker: DeviceIntegrity(checksDebugger: false))
        #else
            integrityNotice = IntegrityNotice(checker: DeviceIntegrity())
        #endif
        let client = APIClient(baseURL: ServerEnvironment.baseURL, session: .pinned(ServerEnvironment.pinEvaluator))
        let store = SessionTokenStore()
        let pins = PinStore()
        sessionFlow = SessionFlow(
            store: store,
            refresher: SessionRefresher(store: store, remote: RemoteAccessTokenRefresher(client: client)),
            launchGuard: FirstLaunchGuard(store: store, pins: pins),
            signIn: SignInUseCase(auth: RemoteAuthRepository(client: client), session: store),
            device: LocalDeviceSecurity(),
            biometrics: LocalBiometrics(),
            profiles: RemoteProfileRepository(client: client),
            pins: pins
        )
        let flow = sessionFlow
        stepUp = StepUpController(biometrics: LocalBiometrics(), pins: pins) { await flow.lockOut() }
    }
}

/// Where the server is and which keys it may use (ADR-005: current key + offline backup key).
enum ServerEnvironment {
    /// The local mock (`backend/`). The host comes from `COINFLIP_API_HOST` (Config/Shared.xcconfig):
    /// `localhost` for the simulator, the Mac's `.local` name for a physical iPhone.
    /// Pins printed by `backend/scripts/generate-cert.sh`.
    static let baseURL: URL = {
        let host = Bundle.main.object(forInfoDictionaryKey: "CoinFlipAPIHost") as? String ?? "localhost"
        guard let url = URL(string: "https://\(host):8080/v1") else { preconditionFailure("Invalid API host") }
        return url
    }()
    static let pins: Set<PublicKeyPin> = [
        PublicKeyPin("EBga9bqx6HTbl+1Jxh/1oyotoF58gZ8GsohxKZI0oqk="),
        PublicKeyPin("r/zdY5AKeVLv9OgVpzDvIuFC+8VtyajXf8lrb7vr/ac="),
    ]
    #if DEBUG
        /// The local certificate is self-signed, so only the pin can vouch for it.
        static let pinEvaluator = PinEvaluator(pins: pins, requiresSystemTrust: false)
    #else
        static let pinEvaluator = PinEvaluator(pins: pins)
    #endif
}
