// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "acronyms-guider",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "AcronymCore", targets: ["AcronymCore"]),
        .executable(name: "acr", targets: ["acr"]),
    ],
    targets: [
        .target(name: "AcronymCore"),
        .executableTarget(name: "acr", dependencies: ["AcronymCore"]),
        .testTarget(name: "AcronymCoreTests", dependencies: ["AcronymCore"]),
        .testTarget(name: "acrTests", dependencies: ["acr", "AcronymCore"]),
    ]
)

#if os(macOS)
package.products.append(.executable(name: "AcronymsApp", targets: ["AcronymsApp"]))
package.targets.append(.executableTarget(name: "AcronymsApp", dependencies: ["AcronymCore"], exclude: ["Resources"]))
#endif
