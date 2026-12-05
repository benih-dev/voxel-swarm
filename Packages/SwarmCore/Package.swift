// swift-tools-version:5.9
import PackageDescription

// Pure-Swift game simulation shared with the iOS app target (the app compiles
// these sources directly). Kept platform-agnostic so it can be tested anywhere.
let package = Package(
    name: "SwarmCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SwarmCore", targets: ["SwarmCore"])],
    targets: [
        .target(name: "SwarmCore"),
        .testTarget(name: "SwarmCoreTests", dependencies: ["SwarmCore"]),
    ]
)
