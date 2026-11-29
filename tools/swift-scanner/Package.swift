// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "SwiftScanner",
  platforms: [.macOS(.v13)],
  dependencies: [
    .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "604.0.0"),
  ],
  targets: [
    .executableTarget(
      name: "swift-scanner",
      dependencies: [
        .product(name: "SwiftSyntax", package: "swift-syntax"),
        .product(name: "SwiftParser", package: "swift-syntax"),
      ],
      path: "Sources/SwiftScanner"
    ),
    .testTarget(
      name: "SwiftScannerTests",
      dependencies: ["swift-scanner"],
      path: "Tests/SwiftScannerTests"
    ),
  ]
)
