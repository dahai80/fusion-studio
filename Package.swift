// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FusionStudio",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "FusionStudio", targets: ["FusionStudio"])
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "FusionStudio",
            path: "FusionStudio",
            exclude: ["Resources/Info.plist"],
            resources: [
                .process("Resources")
            ]
        ),
        // 单元测试
        .testTarget(
            name: "UnitTests",
            dependencies: ["FusionStudio"],
            path: "Tests/UnitTests"
        ),
        // 集成测试
        .testTarget(
            name: "IntegrationTests",
            dependencies: ["FusionStudio"],
            path: "Tests/IntegrationTests"
        ),
        // #440 standing quality bar: production evidence harness (real IPC + filesystem).
        //   Compiles the same app sources (AppSources symlink) minus the SwiftUI @main entry,
        //   so the suite drives the REAL production code paths, not a re-implementation.
        .executableTarget(
            name: "QualityBarSuite",
            path: "Scripts/quality",
            exclude: [
                "AppSources/Resources/Info.plist",
                "AppSources/Resources/monaco-dist",
                "AppSources/Resources/img",
                "AppSources/FusionStudioApp.swift",
            ],
            sources: ["QualityBarSuite.swift", "AppSources"]
        ),
    ]
)