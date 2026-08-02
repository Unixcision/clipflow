// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClipFlow",
    platforms: [
        // Liquid Glass (glassEffect, GlassEffectContainer, scrollEdgeEffectStyle)
        // is macOS 26 Tahoe and later. Spelled as a string because the `.v26`
        // symbol needs swift-tools-version 6.2, which would also flip the
        // package into Swift 6 strict-concurrency mode.
        .macOS("26.0")
    ],
    products: [
        .executable(name: "ClipFlow", targets: ["ClipFlow"])
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.2.0"),
        .package(url: "https://github.com/groue/GRDB.swift", from: "6.29.0")
    ],
    targets: [
        .executableTarget(
            name: "ClipFlow",
            dependencies: [
                "KeyboardShortcuts",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            path: "Sources/ClipFlow"
        )
    ]
)
