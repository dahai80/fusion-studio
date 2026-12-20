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
        //   All non-Swift files under AppSources must be excluded (CI SPM rejects them as
        //   "unexpected input file"); i18n JSONs are owned by this target via its own
        //   Resources copy (Bundle.module needs declared resources). Keep the copies in
        //   sync with FusionStudio/Resources/i18n when dictionaries change.
        .executableTarget(
            name: "QualityBarSuite",
            path: "Scripts/quality",
            exclude: [
                "AppSources/Resources",
                "AppSources/FusionStudioApp.swift",
            ],
            sources: ["QualityBarSuite.swift", "AppSources"],
            resources: [.copy("Resources")]
        ),
    ]
)