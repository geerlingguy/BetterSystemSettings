// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BetterSystemSettings",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "BetterSystemSettings",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
