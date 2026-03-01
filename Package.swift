// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ClaudeIsland",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown", from: "0.5.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.0.0"),
        .package(url: "https://github.com/mixpanel/mixpanel-swift", exact: "4.3.0"),
    ],
    targets: [
        .executableTarget(
            name: "ClaudeIsland",
            dependencies: [
                .product(name: "Markdown", package: "swift-markdown"),
                .product(name: "Sparkle", package: "Sparkle"),
                .product(name: "Mixpanel", package: "mixpanel-swift"),
            ],
            path: "ClaudeIsland",
            exclude: [
                "Assets.xcassets",
                "Info.plist",
                "Resources/ClaudeIsland.entitlements",
            ],
            resources: [
                .copy("Resources/claude-island-state.py"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .unsafeFlags(["-Xfrontend", "-default-isolation", "-Xfrontend", "MainActor"]),
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
    ]
)
