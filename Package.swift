// swift-tools-version: 6.0
import PackageDescription

// The app's logic, with no Apple-only imports, so it builds and tests on Linux.
let package = Package(
    name: "HintsCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "HintsCore", targets: ["HintsCore"]),
    ],
    targets: [
        .target(name: "HintsCore"),
        .testTarget(name: "HintsCoreTests", dependencies: ["HintsCore"]),
    ]
)
