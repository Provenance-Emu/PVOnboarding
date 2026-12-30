// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PVOnboarding",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14), .macCatalyst(.v17), .visionOS(.v1)],
    products: [
        .library(name: "PVOnboardingCore", targets: ["PVOnboardingCore"]),
        .library(name: "PVOnboarding", targets: ["PVOnboarding"])
    ],
    targets: [
        // Foundation only: which steps show, in what order, and what is remembered. No UI, so it
        // can be tested anywhere. The SwiftUI host is a separate target.
        .target(name: "PVOnboardingCore"),
        .target(name: "PVOnboarding", dependencies: ["PVOnboardingCore"]),
        .testTarget(name: "PVOnboardingCoreTests", dependencies: ["PVOnboardingCore", "PVOnboarding"])
    ]
)
