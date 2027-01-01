// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Oppy",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Oppy",
            path: "Sources/Oppy",
            linkerSettings: [.linkedFramework("Carbon")]
        ),
        .testTarget(name: "OppyTests", dependencies: ["Oppy"], path: "Tests/OppyTests"),
    ]
)
