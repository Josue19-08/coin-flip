// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Features",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "LoginFeature", targets: ["LoginFeature"]),
        .library(name: "AccountsFeature", targets: ["AccountsFeature"]),
        .library(name: "TransfersFeature", targets: ["TransfersFeature"]),
        .library(name: "CardsFeature", targets: ["CardsFeature"]),
        .library(name: "SettingsFeature", targets: ["SettingsFeature"]),
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(path: "../Networking"),
        .package(path: "../AppSecurity"),
    ],
    targets: [
        .target(name: "LoginFeature", dependencies: ["Core", "Networking", "AppSecurity"]),
        .testTarget(name: "LoginFeatureTests", dependencies: ["LoginFeature"]),
        .target(name: "AccountsFeature", dependencies: ["Core", "Networking", "AppSecurity"]),
        .testTarget(name: "AccountsFeatureTests", dependencies: ["AccountsFeature"]),
        .target(name: "TransfersFeature", dependencies: ["Core", "Networking", "AppSecurity"]),
        .testTarget(name: "TransfersFeatureTests", dependencies: ["TransfersFeature"]),
        .target(name: "CardsFeature", dependencies: ["Core", "Networking", "AppSecurity"]),
        .testTarget(name: "CardsFeatureTests", dependencies: ["CardsFeature"]),
        .target(name: "SettingsFeature", dependencies: ["Core", "Networking", "AppSecurity"]),
        .testTarget(name: "SettingsFeatureTests", dependencies: ["SettingsFeature"]),
    ]
)
