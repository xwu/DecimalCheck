// swift-tools-version: 6.4

import PackageDescription

let package = Package(
  name: "DecimalCheck",
  platforms: [
    .macOS(.v26),
  ],
  products: [
    .executable(
      name: "DecimalCheck",
      targets: ["DecimalCheck"]),
  ],
  dependencies: [
    .package(
      url: "https://github.com/xwu/DecimalAnnex.git",
      branch: "main",
      traits: ["ConsensusNaN", "CompliantPayload"]),
    .package(
      url: "https://github.com/apple/swift-argument-parser.git",
      from: "1.8.2"),
  ],
  targets: [
    .executableTarget(
      name: "DecimalCheck",
      dependencies: [
        .product(name: "DecimalCore", package: "DecimalAnnex"),
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("ApproachableConcurrency")
      ],
    ),
    .testTarget(
      name: "DecimalCheckTests",
      dependencies: ["DecimalCheck"],
      swiftSettings: [
        .enableUpcomingFeature("ApproachableConcurrency")
      ],
    ),
  ]
)
