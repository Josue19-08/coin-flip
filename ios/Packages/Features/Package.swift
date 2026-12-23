// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Features",
    defaultLocalization: "en",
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
        .package(path: "../DesignSystem"),
        // Test-time only (docs/standards/dependencies, ADR-012).
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0"),
    ],
    targets: [
        .target(
            name: "LoginFeature",
            dependencies: ["Core", "Networking", "AppSecurity", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "LoginFeatureTests",
            dependencies: [
                "LoginFeature", "Core", "AppSecurity", "DesignSystem",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        ),
        .target(
            name: "AccountsFeature",
            dependencies: ["Core", "Networking", "AppSecurity", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AccountsFeatureTests",
            dependencies: [
                "AccountsFeature", "Core", "DesignSystem",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        ),
        .target(
            name: "TransfersFeature",
            dependencies: ["Core", "Networking", "AppSecurity", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "TransfersFeatureTests",
            dependencies: [
                "TransfersFeature", "Core", "AppSecurity", "DesignSystem",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        ),
        .target(
            name: "CardsFeature",
            dependencies: ["Core", "Networking", "AppSecurity", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "CardsFeatureTests",
            dependencies: [
                "CardsFeature", "Core", "AppSecurity", "DesignSystem",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        ),
        .target(
            name: "SettingsFeature",
            dependencies: ["Core", "Networking", "AppSecurity", "DesignSystem"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "SettingsFeatureTests",
            dependencies: [
                "SettingsFeature", "Core", "AppSecurity", "DesignSystem",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"]
        ),
    ]
)
