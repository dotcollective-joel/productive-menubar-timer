// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ProductiveTimer",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ProductiveTimer", targets: ["ProductiveTimer"])
    ],
    targets: [
        .executableTarget(
            name: "ProductiveTimer",
            path: "Sources/ProductiveTimer"
        ),
        .testTarget(
            name: "ProductiveTimerTests",
            dependencies: ["ProductiveTimer"],
            path: "Tests/ProductiveTimerTests",
            resources: [.process("Fixtures")]
        )
    ]
)
