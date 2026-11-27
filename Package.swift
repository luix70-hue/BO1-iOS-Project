// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BO1NativeResearch",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "BO1Core", targets: ["BO1Core"])
    ],
    targets: [
        .target(name: "BO1Core"),
        .testTarget(name: "BO1CoreTests", dependencies: ["BO1Core"])
    ]
)
