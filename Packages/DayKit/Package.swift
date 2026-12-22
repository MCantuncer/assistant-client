// swift-tools-version: 6.2
import PackageDescription

let uiSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

/// App modules. Dependencies point one way:
/// Features -> Integrations, Persistence, DesignSystem -> Domain.
let package = Package(
    name: "DayKit",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "Integrations", targets: ["Integrations"]),
        .library(name: "Features", targets: ["Features"]),
    ],
    dependencies: [
        .package(path: "../Domain"),
    ],
    targets: [
        .target(name: "DesignSystem", swiftSettings: uiSettings),
        .target(name: "Persistence", dependencies: ["Domain"], swiftSettings: uiSettings),
        .target(name: "Integrations", dependencies: ["Domain"], swiftSettings: uiSettings),
        .target(
            name: "Features",
            dependencies: ["Domain", "DesignSystem", "Persistence", "Integrations"],
            swiftSettings: uiSettings
        ),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence", "Domain"], swiftSettings: uiSettings),
    ],
    swiftLanguageModes: [.v6]
)
