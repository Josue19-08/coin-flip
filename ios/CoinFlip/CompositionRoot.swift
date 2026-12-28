import AccountMasking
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
    /// Feature flags (ADR-003): refreshed when signed in and on returning to the foreground.
    let flags: FeatureFlagStore
    /// The public dollar rate, shared by the sign-in ticker and the quick panel.
    let rates: ExchangeRateModel
    /// Language and the quick panel side: what Settings changes and the app remembers.
    let preferences = AppPreferences()
    /// Hides account numbers with the Objective-C class behind the protocol (ADR-006).
    private let masker: any AccountMasker = LegacyAccountMasker()
    private let accounts: any AccountsRepository
    private let transfers: any TransfersRepository
    private let cards: any CardsRepository

    init() {
        #if DEBUG
            // Xcode is always attached while developing; only release builds report a debugger.
            integrityNotice = IntegrityNotice(checker: DeviceIntegrity(checksDebugger: false))
        #else
            integrityNotice = IntegrityNotice(checker: DeviceIntegrity())
        #endif
        let client = APIClient(baseURL: ServerEnvironment.baseURL, session: .pinned(ServerEnvironment.pinEvaluator))
        let store = SessionTokenStore(biometricKeys: KeychainBiometricKeyStore())
        let pins = PinStore()
        let refresher = SessionRefresher(store: store, remote: RemoteAccessTokenRefresher(client: client))
        let api = AuthorizedAPIClient(client: client, tokens: refresher)
        accounts = RemoteAccountsRepository(api: api)
        transfers = RemoteTransfersRepository(api: api)
        cards = RemoteCardsRepository(api: api)
        let flagsSource = RemoteFlagsSource(api: api)
        flags = FeatureFlagStore(fetch: { try await flagsSource.fetch() })
        rates = ExchangeRateModel(provider: RemoteExchangeRateProvider(client: client))
        sessionFlow = SessionFlow(
            store: store,
            refresher: refresher,
            launchGuard: FirstLaunchGuard(store: store, pins: pins),
            signIn: SignInUseCase(auth: RemoteAuthRepository(client: client), session: store),
            device: LocalDeviceSecurity(),
            biometrics: LocalBiometrics(),
            profiles: RemoteProfileRepository(client: client),
            pins: pins,
            pace: .readable
        )
        let flow = sessionFlow
        stepUp = StepUpController(biometrics: VaultBiometrics(vault: store), pins: pins, pace: .readable) {
            await flow.lockOut()
        }
    }

    /// A fresh Accounts tab for each signed-in session, so nothing loaded outlives it.
    func makeAccountsFlow() -> AccountsFlow {
        let flow = sessionFlow
        return AccountsFlow(repository: accounts, masker: masker, pace: .readable) { await flow.sessionDidExpire() }
    }

    /// A fresh cards section for each signed-in session.
    func makeCardsModel() -> CardsModel {
        let flow = sessionFlow
        return CardsModel(cards: cards, masker: masker, stepUp: stepUp, pace: .readable) {
            await flow.sessionDidExpire()
        }
    }

    /// A fresh Transfer tab for each signed-in session.
    func makeTransfersFlow() -> TransfersFlow {
        let flow = sessionFlow
        return TransfersFlow(
            accounts: accounts, transfers: transfers, stepUp: stepUp, flags: flags, masker: masker,
            pace: .readable,
            onSessionExpired: { await flow.sessionDidExpire() }
        )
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
