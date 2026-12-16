// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Stint",
  platforms: [.macOS(.v26)],
  products: [
    .executable(name: "Stint", targets: ["Stint"]),
  ],
  targets: [
    .target(name: "StintCore"),
    .target(name: "StintMac", dependencies: ["StintCore"]),
    .executableTarget(name: "Stint", dependencies: ["StintMac"]),
    .executableTarget(name: "StintSnapshots", dependencies: ["StintMac", "StintCore"]),
    .testTarget(name: "StintCoreTests", dependencies: ["StintCore"]),
    .testTarget(name: "StintMacTests", dependencies: ["StintMac"]),
  ]
)
