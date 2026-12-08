// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MoveKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v13),
        .watchOS(.v8),
        .tvOS(.v15)
    ],
    products: [
        .library(
            name: "MoveKit",
            targets: ["MoveKit"]
        )
    ],
    targets: [
        .target(
            name: "MoveKit"
        ),
        .testTarget(
            name: "MoveKitTests",
            dependencies: ["MoveKit"]
        )
    ]
)
