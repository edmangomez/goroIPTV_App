// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "goroIPTV",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "goroIPTV",
            targets: ["goroIPTV"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/showbie/MobileVLCKit-SPM.git", from: "3.7.3"),
    ],
    targets: [
        .target(
            name: "goroIPTV",
            dependencies: [
                .product(name: "MobileVLCKit", package: "MobileVLCKit-SPM"),
            ],
            linkerSettings: [
                .linkedLibrary("bz2"),
                .linkedLibrary("iconv"),
                .linkedLibrary("z"),
                .linkedLibrary("c++"),
                .linkedFramework("VideoToolbox"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("OpenGLES"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("Security"),
                .linkedFramework("CFNetwork"),
            ]
        ),
    ]
)
