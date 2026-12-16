// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Ferah",
    defaultLocalization: "tr",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "FerahCore",
            path: "Sources/FerahCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Ferah",
            dependencies: ["FerahCore"],
            path: "Sources/Ferah",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "FerahTests",
            dependencies: ["FerahCore"],
            path: "Tests/FerahTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
