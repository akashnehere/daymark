// xcode: set sdk=iOS

// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "DaymarkCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DaymarkCore",
            targets: ["DaymarkCore"]
        )
    ],
    targets: [
        .target(
            name: "DaymarkCore",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "DaymarkCoreTests",
            dependencies: ["DaymarkCore"]
        )
    ]
)
