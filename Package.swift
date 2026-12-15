// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EkranKontrol",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "DisplayKit", targets: ["DisplayKit"]),
        .executable(name: "EkranKontrol", targets: ["EkranKontrol"]),
    ],
    targets: [
        .target(name: "DisplayKit"),
        .executableTarget(name: "EkranKontrol", dependencies: ["DisplayKit"]),
        .testTarget(name: "DisplayKitTests", dependencies: ["DisplayKit"]),
    ],
    swiftLanguageModes: [.v5]
)
