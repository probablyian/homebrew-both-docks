// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BothDocks",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "BothDocksCore"),
        .executableTarget(name: "BothDocks", dependencies: ["BothDocksCore"]),
        .testTarget(name: "BothDocksCoreTests", dependencies: ["BothDocksCore"]),
    ]
)
