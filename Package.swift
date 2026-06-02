// swift-tools-version: 6.2.1
import PackageDescription

let package = Package(
    name: "LuhnifySDK",
    platforms: [
        .iOS(.v15), 
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "LuhnifySDK",
            targets: ["LuhnifySDK"]),
    ],
    targets: [
        .target(
            name: "LuhnifySDK"),
        .testTarget(
            name: "LuhnifySDKTests",
            dependencies: ["LuhnifySDK"]),
    ]
)