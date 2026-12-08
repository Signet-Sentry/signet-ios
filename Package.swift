// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Signet",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "Signet", targets: ["Signet"])],
    targets: [
        .target(name: "Signet", path: "Sources/Signet"),
    ]
)
