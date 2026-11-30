import AccountsFeature
import AppSecurity
import CardsFeature
import Core
import LoginFeature
import Networking
import SettingsFeature
import TransfersFeature

/// The only place that knows every module. It builds the dependencies and connects them.
struct CompositionRoot: Sendable {
    /// Modules wired into the app. Real wiring replaces this list as the features are built.
    let moduleNames: [String] = [
        CoreInfo.moduleName,
        NetworkingInfo.moduleName,
        AppSecurityInfo.moduleName,
        LoginFeatureInfo.moduleName,
        AccountsFeatureInfo.moduleName,
        TransfersFeatureInfo.moduleName,
        CardsFeatureInfo.moduleName,
        SettingsFeatureInfo.moduleName,
    ]
}
