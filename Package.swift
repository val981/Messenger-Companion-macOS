// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MessengerCompanion",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "MessengerCompanion",
            path: "Sources/MessengerCompanion"
        ),
        .testTarget(
            name: "MessengerCompanionTests",
            path: "Tests/MessengerCompanionTests"
        )
    ]
)
