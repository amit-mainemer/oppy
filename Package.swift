// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WallE",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "WallE",
            path: "Sources/WallE",
            linkerSettings: [.linkedFramework("Carbon")]
        ),
        .testTarget(name: "WallETests", dependencies: ["WallE"], path: "Tests/WallETests"),
    ]
)
