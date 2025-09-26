// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BitGuard",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    dependencies: [
        // Cryptography
        .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0"),
        .package(url: "https://github.com/krzyzanowskim/CryptoSwift.git", from: "1.8.0"),

        // For BigInt operations
        .package(url: "https://github.com/attaswift/BigInt.git", from: "5.3.0")
    ],
    targets: [
        // Main app target - using actual app files as library for testing
        .target(
            name: "BitGuardKit",
            dependencies: [
                .product(name: "Crypto", package: "swift-crypto"),
                .product(name: "CryptoSwift", package: "CryptoSwift"),
                .product(name: "BigInt", package: "BigInt")
            ],
            path: "BitGuard",
            exclude: [
                "BitGuardApp.swift",
                "ContentView.swift",
                "Info.plist",
                "Assets.xcassets",
                "Preview Content"
            ]
        ),

        // Test target
        .testTarget(
            name: "BitGuardTests",
            dependencies: ["BitGuardKit"],
            path: "Tests"
        )
    ],
    swiftLanguageVersions: [.v5]
)