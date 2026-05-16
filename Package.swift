// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SwiftXatlas",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "Xatlas", targets: ["Xatlas"]),
    ],
    targets: [
        .target(
            name: "Cxatlas",
            path: "Sources/Cxatlas",
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("include"),
                // Silence xatlas's internal XA_DEBUG_ASSERTs. They aren't meant
                // to fire in consumer builds and trip on legitimate error paths
                // (e.g. AddMesh returning InvalidIndexCount, then Destroy).
                .define("NDEBUG"),
            ]
        ),
        .target(
            name: "Xatlas",
            dependencies: ["Cxatlas"],
            path: "Sources/Xatlas",
            swiftSettings: [
                .interoperabilityMode(.Cxx),
            ]
        ),
        .testTarget(
            name: "XatlasTests",
            dependencies: ["Xatlas"],
            path: "Tests/XatlasTests",
            resources: [
                .copy("Resources/cube.obj"),
                .copy("Resources/gazebo.obj"),
            ],
            swiftSettings: [
                .interoperabilityMode(.Cxx),
            ]
        ),
    ],
    cxxLanguageStandard: .cxx14
)
