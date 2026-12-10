// swift-tools-version: 6.2
import PackageDescription

// Every target compiles with the same strictness: a warning fails the build, and the stricter upcoming language rules are already on.
let strict: [SwiftSetting] = [
  .treatAllWarnings(as: .error),
  .enableUpcomingFeature("ExistentialAny"),
  .enableUpcomingFeature("InternalImportsByDefault"),
  .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
  name: "Panoptic",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "PanopticCore", swiftSettings: strict),
    .executableTarget(name: "Panoptic", dependencies: ["PanopticCore"], swiftSettings: strict),
    .testTarget(name: "PanopticCoreTests", dependencies: ["PanopticCore"], swiftSettings: strict),
  ]
)
