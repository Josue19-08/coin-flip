import AppSecurity
import Foundation

/// What the "Security" group of Settings says: whether Face ID (or Touch ID) and the app PIN are
/// in place. Read-only: they are set up when the user first signs in on this iPhone.
struct SecurityOverview: Equatable {
    let biometricKind: BiometricKind
    let hasPin: Bool

    var biometricTitle: LocalizedStringResource {
        switch biometricKind {
        case .faceID: .settings("settings.faceid")
        case .touchID: .settings("settings.touchid")
        case .none: .settings("settings.biometrics")
        }
    }

    var biometricValue: LocalizedStringResource {
        biometricKind == .none ? .settings("settings.unavailable") : .settings("settings.on")
    }

    var pinValue: LocalizedStringResource {
        hasPin ? .settings("settings.pin.set") : .settings("settings.pin.missing")
    }

    var biometricSymbol: String {
        switch biometricKind {
        case .touchID: "touchid"
        case .faceID, .none: "faceid"
        }
    }
}

/// "1.0 (12)" for the footer, from the app's Info.plist.
struct AppVersion: Equatable {
    let short: String
    let build: String

    init(short: String, build: String) {
        self.short = short
        self.build = build
    }

    init(bundle: Bundle = .main) {
        short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}
