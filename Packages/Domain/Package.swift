// swift-tools-version: 6.2
import PackageDescription

/// Pure rules of the app: plans, streaks, postpone, progression, the day's layout.
/// Foundation only, so it builds and tests on macOS and Linux.
let package = Package(
    name: "Domain",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
    ],
    targets: [
        .target(name: "Domain"),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
    ],
    swiftLanguageModes: [.v6]
)
