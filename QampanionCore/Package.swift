// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "QampanionCore",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "QampanionCore", targets: ["QampanionCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-log", from: "1.6.0"),
        .package(url: "https://github.com/swiftlang/swift-subprocess.git", from: "1.0.3"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.3.0"),
        .package(url: "https://github.com/Kolos65/Mockable", from: "0.6.5"),
    ],
    targets: [
        .target(
            name: "QampanionCore",
            dependencies: [
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Subprocess", package: "swift-subprocess"),
                .product(name: "Yams", package: "Yams"),
                .product(name: "Mockable", package: "Mockable"),
            ],
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency"),
                .swiftLanguageMode(.v6),
                .define("MOCKING", .when(configuration: .debug)),
            ],
        ),
        .testTarget(
            name: "QampanionCoreTests",
            dependencies: [
                "QampanionCore",
                .product(name: "Mockable", package: "Mockable"),
            ],
        ),
    ],
)
