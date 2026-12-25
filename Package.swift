// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

var targets: [Target] = [
    // Targets are the basic building blocks of a package, defining a module or a test suite.
    // Targets can depend on other targets in this package and products from dependencies.
    .target(
        name: "BlockchainDataStructure",
        dependencies: [
            .product(name: "Crypto", package: "swift-crypto")
        ],
        swiftSettings: [
            .enableUpcomingFeature("ApproachableConcurrency")
        ]
    ),
    .testTarget(
        name: "BlockchainDataStructureTests",
        dependencies: ["BlockchainDataStructure"],
        swiftSettings: [
            .enableUpcomingFeature("ApproachableConcurrency")
        ]
    ),
    // Cross-platform example (JSON persistence only): builds on Linux as well as Apple platforms.
    .executableTarget(
        name: "Examples",
        dependencies: ["BlockchainDataStructure"],
        swiftSettings: [
            .enableUpcomingFeature("ApproachableConcurrency")
        ]
    )
]

#if canImport(SwiftData)
// Apple-only example (SwiftData persistence): SwiftData does not exist on Linux, so this target
// is excluded from the manifest entirely when building there.
targets.append(
    .executableTarget(
        name: "SwiftDataExample",
        dependencies: ["BlockchainDataStructure"],
        swiftSettings: [
            .enableUpcomingFeature("ApproachableConcurrency")
        ]
    )
)
#endif

let package = Package(
    name: "swift-blockchain-datastructure",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other
        // packages.
        .library(
            name: "BlockchainDataStructure",
            targets: ["BlockchainDataStructure"]
        )
    ],
    dependencies: [
        // Cross-platform crypto (CryptoKit on Apple platforms, BoringSSL on Linux) so the library
        // builds and behaves identically on Linux, where server-side frameworks such as Vapor run.
        .package(url: "https://github.com/apple/swift-crypto.git", "1.0.0" ..< "6.0.0")
    ],
    targets: targets
)
