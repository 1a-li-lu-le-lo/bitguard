// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "BitGuard",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "BitGuardCore",
            targets: ["BitGuardCore"]
        ),
        .library(
            name: "BitGuardUI",
            targets: ["BitGuardUI"]
        ),
        .library(
            name: "BitcoinKit",
            targets: ["BitcoinKit"]
        )
    ],
    dependencies: [
        // Bitcoin and Cryptography
        .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0"),
        .package(url: "https://github.com/attaswift/BigInt.git", from: "5.3.0"),

        // Networking
        .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.8.0"),

        // Database
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.24.0"),

        // QR Code
        .package(url: "https://github.com/dagronf/QRCode.git", from: "16.0.0"),

        // Logging
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0"),

        // Testing
        .package(url: "https://github.com/Quick/Quick.git", from: "7.3.0"),
        .package(url: "https://github.com/Quick/Nimble.git", from: "13.1.0")
    ],
    targets: [
        // Core Business Logic
        .target(
            name: "BitGuardCore",
            dependencies: [
                .product(name: "Crypto", package: "swift-crypto"),
                .product(name: "BigInt", package: "BigInt"),
                .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "Logging", package: "swift-log"),
                "BitcoinKit"
            ],
            path: "Sources/BitGuardCore"
        ),

        // UI Components
        .target(
            name: "BitGuardUI",
            dependencies: [
                "BitGuardCore",
                .product(name: "QRCode", package: "QRCode")
            ],
            path: "Sources/BitGuardUI"
        ),

        // Bitcoin Library
        .target(
            name: "BitcoinKit",
            dependencies: [
                .product(name: "Crypto", package: "swift-crypto"),
                .product(name: "BigInt", package: "BigInt")
            ],
            path: "Sources/BitcoinKit"
        ),

        // Hardware Wallet Support
        .target(
            name: "HardwareWalletKit",
            dependencies: [
                "BitcoinKit",
                .product(name: "Logging", package: "swift-log")
            ],
            path: "Sources/HardwareWalletKit"
        ),

        // Test Targets
        .testTarget(
            name: "BitGuardCoreTests",
            dependencies: [
                "BitGuardCore",
                .product(name: "Quick", package: "Quick"),
                .product(name: "Nimble", package: "Nimble")
            ],
            path: "Tests/BitGuardCoreTests"
        ),

        .testTarget(
            name: "BitcoinKitTests",
            dependencies: [
                "BitcoinKit",
                .product(name: "Quick", package: "Quick"),
                .product(name: "Nimble", package: "Nimble")
            ],
            path: "Tests/BitcoinKitTests"
        ),

        .testTarget(
            name: "IntegrationTests",
            dependencies: [
                "BitGuardCore",
                "BitcoinKit",
                "HardwareWalletKit"
            ],
            path: "Tests/IntegrationTests"
        )
    ],
    swiftLanguageVersions: [.v5]
)