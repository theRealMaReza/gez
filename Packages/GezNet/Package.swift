// swift-tools-version:5.9
import PackageDescription
import Foundation

// Phase 19: networking for multiplayer, kept out of GezCore (which stays
// pure simulation). The Epic Online Services C layer (CGezEOS) is always
// built; it only talks to Epic when the SDK headers were copied into
// Sources/CGezEOS/eos-include (CI does this from the private eos-sdk repo;
// the folder is git-ignored, so the public repo never holds the SDK).
// Epic's library itself is loaded at run time.
let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let eosHeaders = here.appendingPathComponent("Sources/CGezEOS/eos-include/eos_sdk.h").path
let hasEOS = FileManager.default.fileExists(atPath: eosHeaders)

var eosCSettings: [CSetting] = []
if hasEOS {
    eosCSettings = [.define("GEZ_EOS"), .headerSearchPath("eos-include")]
}

let package = Package(
    name: "GezNet",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GezNet", targets: ["GezNet"]),
        .executable(name: "gez-mp-runner", targets: ["gez-mp-runner"])
    ],
    dependencies: [
        .package(path: "../GezCore")
    ],
    targets: [
        .target(
            name: "CGezEOS",
            exclude: ["eos-include"],
            cSettings: eosCSettings,
            linkerSettings: [.linkedLibrary("dl", .when(platforms: [.linux]))]
        ),
        .target(
            name: "GezNet",
            dependencies: ["CGezEOS", .product(name: "GezCore", package: "GezCore")]
        ),
        .executableTarget(
            name: "gez-mp-runner",
            dependencies: ["GezNet", .product(name: "GezCore", package: "GezCore")]
        ),
        .testTarget(name: "GezNetTests", dependencies: ["GezNet"])
    ]
)
