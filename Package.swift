// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Panoptic",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "PanopticCore"),
    .executableTarget(name: "Panoptic", dependencies: ["PanopticCore"]),
    .testTarget(name: "PanopticCoreTests", dependencies: ["PanopticCore"]),
  ]
)
