// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "NumberRollUpStudio",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "NumberRollUpStudio", targets: ["NumberRollUpStudio"])
    ],
    targets: [
        .executableTarget(
            name: "NumberRollUpStudio",
            path: "Sources/NumberRollUpStudio"
        )
    ]
)
