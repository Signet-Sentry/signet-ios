// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Signet",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "Signet", targets: ["Signet"]),
    ],
    targets: [
        // Shipped as a compiled binary framework, not source. The privacy manifest and the required-reason-API declaration travel inside it.
        .binaryTarget(name: "Signet", path: "Signet.xcframework"),
    ]
)
