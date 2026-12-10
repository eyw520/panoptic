// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "StatMenu",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "StatMenuCore"),
    .executableTarget(name: "StatMenu", dependencies: ["StatMenuCore"]),
    .testTarget(name: "StatMenuCoreTests", dependencies: ["StatMenuCore"]),
  ]
)
