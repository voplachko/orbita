// swift-tools-version: 6.0
// OrbitaKit — детерминированный финансовый движок Orbita.
// Без UI, без SwiftData, без сети. См. Docs/05_MOCK_ENGINE.md.

import PackageDescription

let package = Package(
    name: "OrbitaKit",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "OrbitaEngine", targets: ["OrbitaEngine"]),
    ],
    targets: [
        .target(name: "OrbitaEngine"),
        .testTarget(
            name: "OrbitaEngineTests",
            dependencies: ["OrbitaEngine"]
        ),
    ]
)
