// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevMomentum",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "DevMomentum", targets: ["DevMomentum"])
    ],
    targets: [
        .target(
            name: "DevMomentumCore",
            path: "Sources/DevMomentumCore"
        ),
        .executableTarget(
            name: "DevMomentum",
            dependencies: ["DevMomentumCore"],
            path: "Sources/DevMomentum"
        ),
        .testTarget(
            name: "DevMomentumTests",
            dependencies: ["DevMomentumCore", "DevMomentum"],
            path: "Tests/DevMomentumTests"
        )
    ]
)
