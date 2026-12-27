// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "AXON", platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(name: "AXON"),
    .testTarget(name: "AXONTests", dependencies: ["AXON"], path: "Tests"),
  ])
