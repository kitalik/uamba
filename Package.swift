// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "LayoutSwitcher",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "SwitchKit"),
        .executableTarget(name: "SwitchApp", dependencies: ["SwitchKit"]),
        .executableTarget(name: "corecheck", dependencies: ["SwitchKit"]),
        .executableTarget(name: "livecheck", dependencies: ["SwitchKit"]),
    ]
)
