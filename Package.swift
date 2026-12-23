// swift-tools-version: 5.9
// #claude
import PackageDescription

let package = Package(
    name: "MenuBarFold",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MenuBarFoldCore", path: "Sources/MenuBarFoldCore"),
        .executableTarget(name: "MenuBarFold", dependencies: ["MenuBarFoldCore"], path: "Sources/MenuBarFold"),
        .testTarget(name: "MenuBarFoldCoreTests", dependencies: ["MenuBarFoldCore"], path: "Tests/MenuBarFoldCoreTests")
    ]
)
