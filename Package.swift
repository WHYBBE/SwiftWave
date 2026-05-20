// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SwiftWave",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "SwiftWave",
            path: "Sources/SwiftWave"
        )
    ]
)
