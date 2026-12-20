// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "FiscalOracle",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "FiscalOracleCore", targets: ["FiscalOracleCore"])
    ],
    targets: [
        .target(
            name: "FiscalOracleCore",
            resources: [.copy("Resources/Content")]
        ),
        .testTarget(
            name: "FiscalOracleCoreTests",
            dependencies: ["FiscalOracleCore"],
            resources: [.copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v5]
)
