// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "visua-lll",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "LLLCore"),
        .target(name: "LLLClient", dependencies: ["LLLCore"]),
        .executableTarget(name: "VisuaLLL", dependencies: ["LLLCore", "LLLClient"]),
        .executableTarget(name: "visua-probe", dependencies: ["LLLCore", "LLLClient"], path: "Sources/VisuaProbe"),
        .testTarget(name: "LLLCoreTests", dependencies: ["LLLCore"]),
        .testTarget(name: "LLLClientTests", dependencies: ["LLLClient"]),
    ],
    swiftLanguageModes: [.v5]
)
