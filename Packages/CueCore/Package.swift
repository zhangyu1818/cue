// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "CueCore",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "CueShared", targets: ["CueShared"]),
        .library(name: "CueSelection", targets: ["CueSelection"]),
        .library(name: "CueOverlaySupport", targets: ["CueOverlaySupport"]),
        .library(name: "CueTranslationDomain", targets: ["CueTranslationDomain"]),
        .library(name: "CueProviderOpenAI", targets: ["CueProviderOpenAI"]),
        .library(name: "CueAppSupport", targets: ["CueAppSupport"])
    ],
    targets: [
        .target(
            name: "CueShared"
        ),
        .target(
            name: "CueSelection",
            dependencies: ["CueShared"]
        ),
        .target(
            name: "CueOverlaySupport",
            dependencies: ["CueShared"]
        ),
        .target(
            name: "CueTranslationDomain",
            dependencies: ["CueShared"]
        ),
        .target(
            name: "CueProviderOpenAI",
            dependencies: ["CueShared", "CueTranslationDomain"]
        ),
        .target(
            name: "CueAppSupport",
            dependencies: [
                "CueShared",
                "CueSelection",
                "CueOverlaySupport",
                "CueTranslationDomain",
                "CueProviderOpenAI"
            ]
        ),
        .testTarget(
            name: "CueSharedTests",
            dependencies: ["CueShared"]
        ),
        .testTarget(
            name: "CueSelectionTests",
            dependencies: ["CueSelection", "CueShared"]
        ),
        .testTarget(
            name: "CueOverlaySupportTests",
            dependencies: ["CueOverlaySupport", "CueShared"]
        ),
        .testTarget(
            name: "CueTranslationDomainTests",
            dependencies: ["CueTranslationDomain", "CueShared"]
        ),
        .testTarget(
            name: "CueProviderOpenAITests",
            dependencies: ["CueProviderOpenAI", "CueTranslationDomain", "CueShared"]
        )
    ]
)
