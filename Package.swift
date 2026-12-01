// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Wavy",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "Wavy",
            targets: ["Wavy"]
        )
    ],
    targets: [
        .target(
            name: "Wavy"
        ),
        .testTarget(
            name: "WavyTests",
            dependencies: ["Wavy"]
        )
    ]
)
