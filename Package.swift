// swift-tools-version:6.0
import PackageDescription

let openUI = Target.Dependency.product(name: "OpenUI", package: "openui")

let package = Package(
    name: "NexusX",
    platforms: [.iOS(.v17), .macOS(.v14)],
    dependencies: [.package(url: "https://github.com/thesysdev/openui", from: "1.3.1")],
    targets: [
        .target(name: "AIKit", dependencies: [openUI]),
        .executableTarget(name: "NexusX", dependencies: ["AIKit", openUI]),
        .testTarget(name: "SpecTests", dependencies: ["AIKit", openUI]),
    ],
    swiftLanguageModes: [.v5]
)
