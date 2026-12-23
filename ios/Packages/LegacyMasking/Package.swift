// swift-tools-version: 6.0
import PackageDescription

// SPM targets hold one language each (ADR-006): the Objective-C class and its Swift adapter are two
// targets, and only the adapter is a product, so nothing else can import the Objective-C one.
let package = Package(
    name: "LegacyMasking",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "AccountMasking", targets: ["AccountMasking"])
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        .target(name: "LegacyMasking"),
        .target(name: "AccountMasking", dependencies: ["LegacyMasking", "Core"]),
        .testTarget(name: "LegacyMaskingTests", dependencies: ["LegacyMasking", "AccountMasking", "Core"]),
        // Objective-C, calling the Swift adapter: the other direction of the interop.
        .testTarget(name: "LegacyMaskingObjCTests", dependencies: ["AccountMasking"]),
    ]
)
