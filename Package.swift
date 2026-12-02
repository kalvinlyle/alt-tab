// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MacAltTab",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MacAltTabCore", targets: ["MacAltTabCore"]),
        .executable(name: "MacAltTab", targets: ["MacAltTab"])
    ],
    targets: [
        .target(
            name: "MacAltTabCore",
            path: "Sources/MacAltTabCore"
        ),
        .executableTarget(
            name: "MacAltTab",
            dependencies: ["MacAltTabCore"],
            path: "Sources/MacAltTab",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "MacAltTabCoreTests",
            dependencies: ["MacAltTabCore"],
            path: "Tests/MacAltTabCoreTests"
        )
    ]
)
