// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Bridge", platforms: [.macOS(.v14)],
  dependencies: [
    .package(url: "https://github.com/stasel/WebRTC.git", exact: "159.0.0")
  ],
  targets: [
    .executableTarget(name: "Bridge", dependencies: ["WebRTC"]),
    .testTarget(name: "BridgeTests", dependencies: ["Bridge", "WebRTC"]),
  ])
