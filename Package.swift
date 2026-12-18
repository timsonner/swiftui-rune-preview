// swift-tools-version: 6.0
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "swiftui-rune-preview",
    products: [
        .library(name: "SwiftUI", targets: ["SwiftUI"]),
        .library(name: "PreviewRuntime", targets: ["PreviewRuntime"]),
        .library(name: "MapKit", targets: ["MapKit"]),
        .library(name: "CoreLocation", targets: ["CoreLocation"]),
        .library(
            name: "PreviewStack",
            type: .dynamic,
            targets: ["CoreLocation", "SwiftUI", "MapKit", "PreviewRuntime"]
        ),
        .library(name: "ClearAirLike", targets: ["ClearAirLike"]),
        .library(name: "ClearAirLikeMap", targets: ["ClearAirLikeMap"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "603.0.0"),
    ],
    targets: [
        .macro(
            name: "SwiftUIMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "SwiftUI",
            dependencies: ["SwiftUIMacros"],
            path: "Sources/SwiftUILinux",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "CoreLocation",
            path: "Sources/CoreLocationStub",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "MapKit",
            dependencies: ["SwiftUI", "CoreLocation"],
            path: "Sources/MapKitStub",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "PreviewRuntime",
            dependencies: ["SwiftUI"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "ClearAirLike",
            dependencies: ["SwiftUI"],
            path: "Samples/ClearAirLike",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "ClearAirLikeMap",
            dependencies: ["SwiftUI", "MapKit"],
            path: "Samples/ClearAirLikeMap",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "SwiftUITests",
            dependencies: ["SwiftUI", "PreviewRuntime"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
