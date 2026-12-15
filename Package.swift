// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ScreenDeck",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "DisplayKit", targets: ["DisplayKit"]),
        .executable(name: "ScreenDeck", targets: ["ScreenDeck"]),
    ],
    targets: [
        .target(name: "DisplayKit"),
        .executableTarget(name: "ScreenDeck", dependencies: ["DisplayKit"]),
        .testTarget(name: "DisplayKitTests", dependencies: ["DisplayKit"]),
    ],
    swiftLanguageModes: [.v5]
)
