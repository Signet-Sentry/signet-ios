// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Signet",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "Signet", targets: ["Signet"])],
    targets: [
        // The privacy manifest (what the SDK collects and the required-reason APIs it uses) ships with the library.
        .target(name: "Signet", path: "Sources/Signet", resources: [.copy("PrivacyInfo.xcprivacy")]),
    ]
)
