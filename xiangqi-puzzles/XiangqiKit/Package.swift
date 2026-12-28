// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "XiangqiKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "XiangqiKit", targets: ["XiangqiKit"]),
    ],
    targets: [
        .target(name: "XiangqiKit", resources: [.process("Resources")]),
        // Developer tool that mines new puzzles from self-play. Not shipped in the app.
        .executableTarget(name: "PuzzleGen", dependencies: ["XiangqiKit"]),
        .testTarget(name: "XiangqiKitTests", dependencies: ["XiangqiKit"]),
    ]
)
