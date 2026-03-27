// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "LLMNotch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "LLMNotch",
            targets: ["LLMNotchApp"]
        )
    ],
    targets: [
        .executableTarget(
            name: "LLMNotchApp",
            path: "Sources/LLMNotchApp"
        )
    ]
)
