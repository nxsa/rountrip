// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Roundtrip",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Roundtrip", targets: ["Roundtrip"]),
        .library(name: "RoundtripCore", targets: ["RoundtripCore"])
    ],
    targets: [
        .systemLibrary(
            name: "CSQLite",
            path: "Sources/CSQLite"
        ),
        .target(
            name: "RoundtripCore",
            dependencies: ["CSQLite"],
            path: "Sources/RoundtripCore"
        ),
        .executableTarget(
            name: "Roundtrip",
            dependencies: ["RoundtripCore"],
            path: "Sources/Roundtrip"
        ),
        .testTarget(
            name: "RoundtripTests",
            dependencies: ["RoundtripCore", "Roundtrip"],
            path: "Tests/RoundtripTests"
        )
    ]
)
