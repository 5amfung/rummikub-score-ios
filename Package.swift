// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Scorekeeper",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "Scorekeeper", path: "tile-score-ios/Model"),
        .testTarget(name: "ScorekeeperTests", dependencies: ["Scorekeeper"], path: "Tests")
    ]
)
