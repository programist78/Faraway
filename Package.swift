// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Faraway",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Faraway", targets: ["Faraway"])
    ],
    targets: [
        .executableTarget(
            name: "Faraway",
            path: "Sources/Faraway",
            linkerSettings: [
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .testTarget(
            name: "FarawayTests",
            dependencies: ["Faraway"],
            path: "Tests/FarawayTests"
        )
    ]
)
