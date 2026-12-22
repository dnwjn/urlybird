// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "URLyBird",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "URLyBird", targets: ["URLyBird"]),
    ],
    targets: [
        // Layering: URLyBird (app) → URLyBirdPlatform → URLyBirdBrowsers → URLyBirdCore.
        .target(name: "URLyBirdCore"),
        .target(name: "URLyBirdBrowsers", dependencies: ["URLyBirdCore"]),
        .target(name: "URLyBirdPlatform", dependencies: ["URLyBirdCore", "URLyBirdBrowsers"]),
        .executableTarget(
            name: "URLyBird",
            dependencies: ["URLyBirdCore", "URLyBirdBrowsers", "URLyBirdPlatform"]
        ),
        .testTarget(name: "URLyBirdCoreTests", dependencies: ["URLyBirdCore"]),
        .testTarget(
            name: "URLyBirdBrowsersTests",
            dependencies: ["URLyBirdBrowsers", "URLyBirdCore"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "URLyBirdPlatformTests", dependencies: ["URLyBirdPlatform", "URLyBirdCore"]),
    ]
)
