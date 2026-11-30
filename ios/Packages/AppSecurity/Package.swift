// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppSecurity",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "AppSecurity", targets: ["AppSecurity"]),
    ],
    dependencies: [
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "AppSecurity", dependencies: ["Core"]),
        .testTarget(name: "AppSecurityTests", dependencies: ["AppSecurity"]),
    ]
)
