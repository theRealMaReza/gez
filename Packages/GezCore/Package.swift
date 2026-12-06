// swift-tools-version:5.9
import PackageDescription

// GezCore is the pure-Swift simulation: calendar, daily tick, economy,
// diplomacy, war, sieges and battle resolution. It must not import any
// Apple-only framework (SwiftUI, Metal, UIKit, AppKit) so it stays portable
// and testable on its own.
let package = Package(
    name: "GezCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "GezCore", targets: ["GezCore"])
    ],
    targets: [
        .target(
            name: "GezCore",
            resources: [
                .copy("Resources/scenario1453.json"),
                .copy("Resources/economy1453.json"),
                .copy("Resources/characters1453.json"),
                .copy("Resources/appearances1453.json"),
                .copy("Resources/government1453.json"),
                .copy("Resources/military1453.json"),
                .copy("Resources/navy1453.json"),
                .copy("Resources/diplomacy1453.json"),
                .copy("Resources/faith1453.json"),
                .copy("Resources/calamity1453.json"),
                .copy("Resources/technology1453.json"),
                .copy("Resources/events1453.json"),
                .copy("Resources/ai_goals1453.json"),
                .copy("Resources/rulings1453.json"),
                .copy("Resources/missions1453.json"),
                .copy("Resources/chronicle_templates.json"),
                .copy("Resources/provinces1453.idmap"),
                .copy("Resources/seas1453.idmap")
            ]
        ),
        .testTarget(name: "GezCoreTests", dependencies: ["GezCore"])
    ]
)
