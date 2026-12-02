// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MacAltTab",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "AltTabCore", targets: ["AltTabCore"]),
        .executable(name: "MacAltTab", targets: ["MacAltTab"])
    ],
    targets: [
        .target(
            name: "AltTabCore",
            path: "Sources/AltTabCore"
        ),
        .executableTarget(
            name: "MacAltTab",
            dependencies: ["AltTabCore"],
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
            name: "AltTabCoreTests",
            dependencies: ["AltTabCore"],
            path: "Tests/AltTabCoreTests"
        )
    ]
)
