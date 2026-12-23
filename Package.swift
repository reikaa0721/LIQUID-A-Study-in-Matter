// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "LiquidCore", targets: [
    .target(name: "LiquidCore", path: "Core"),
    .testTarget(name: "LiquidCoreTests", dependencies: ["LiquidCore"], path: "Tests")
])
