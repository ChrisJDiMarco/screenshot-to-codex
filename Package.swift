// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ScreenshotToCodex",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ScreenshotToCodexCore", targets: ["ScreenshotToCodexCore"]),
        .library(name: "ScreenshotToCodexApp", targets: ["ScreenshotToCodexApp"]),
        .executable(name: "ScreenshotToCodex", targets: ["ScreenshotToCodexMain"])
    ],
    targets: [
        .target(name: "ScreenshotToCodexCore"),
        .target(
            name: "ScreenshotToCodexApp",
            dependencies: ["ScreenshotToCodexCore"],
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Speech")
            ]
        ),
        .executableTarget(
            name: "ScreenshotToCodexMain",
            dependencies: ["ScreenshotToCodexApp"],
            path: "Sources/ScreenshotToCodexMain",
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "ScreenshotToCodexCoreTests",
            dependencies: ["ScreenshotToCodexCore"]
        ),
        .testTarget(
            name: "ScreenshotToCodexAppTests",
            dependencies: ["ScreenshotToCodexApp"]
        )
    ]
)
