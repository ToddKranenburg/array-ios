// swift-tools-version: 5.9
import PackageDescription

// Platform-independent domain and persistence tests. App targets live in Xcode.
let package = Package(
    name: "GatherCore",
    platforms: [.macOS(.v13)],
    products: [.library(name: "GatherCore", targets: ["GatherCore"])],
    targets: [
        .target(name: "GatherCore", path: "Shared", exclude: ["CaptureIntent.swift"], sources: ["Core.swift"]),
        .testTarget(name: "GatherCoreTests", dependencies: ["GatherCore"], path: "Tests")
    ]
)
