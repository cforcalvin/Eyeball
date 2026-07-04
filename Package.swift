// swift-tools-version: 6.0
// SPDX-License-Identifier: MIT
import PackageDescription

let package = Package(
    name: "Eyeball",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(name: "Eyeball", targets: ["Eyeball"]),
        .library(name: "EyeballCore", targets: ["EyeballCore"]),
    ],
    targets: [
        .target(
            name: "EyeballCore",
            path: "Sources/EyeballCore"
        ),
        .executableTarget(
            name: "Eyeball",
            dependencies: ["EyeballCore"],
            path: "Sources/Eyeball"
        ),
        .testTarget(
            name: "EyeballCoreTests",
            dependencies: ["EyeballCore"],
            path: "Tests/EyeballCoreTests"
        ),
    ]
)
