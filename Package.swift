// swift-tools-version: 6.2.1
import PackageDescription

let package = Package(
    name: "BelloValidationSDK",
    platforms: [
        .iOS(.v15), 
        .macOS(.v14) // Ajuste para versiones modernas
    ],
    products: [
        .library(
            name: "BelloValidationSDK",
            targets: ["BelloValidationSDK"]),
    ],
    targets: [
        .target(
            name: "BelloValidationSDK"),
        .testTarget(
            name: "BelloValidationSDKTests",
            dependencies: ["BelloValidationSDK"]),
    ]
)