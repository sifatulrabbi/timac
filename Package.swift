// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Timac",
  platforms: [.macOS(.v26)],
  products: [
    .executable(name: "Timac", targets: ["Timac"]),
  ],
  targets: [
    .target(name: "TimacCore"),
    .target(name: "TimacMac", dependencies: ["TimacCore"]),
    .executableTarget(name: "Timac", dependencies: ["TimacMac"]),
    .executableTarget(name: "TimacSnapshots", dependencies: ["TimacMac", "TimacCore"]),
    .testTarget(name: "TimacCoreTests", dependencies: ["TimacCore"]),
    .testTarget(name: "TimacMacTests", dependencies: ["TimacMac"]),
  ]
)
