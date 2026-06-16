// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CleanMyMacClone",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "CleanMyMacClone",
            path: "Sources/CleanMyMacClone"
        ),
        .testTarget(
            name: "CleanMyMacCloneTests",
            dependencies: ["CleanMyMacClone"],
            path: "Tests/CleanMyMacCloneTests"
        )
    ]
)
