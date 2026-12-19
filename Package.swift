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
        .library(name: "Combine", targets: ["Combine"]),
        .library(name: "UIKit", targets: ["UIKit"]),
        .library(name: "CoreGraphics", targets: ["CoreGraphics"]),
        .library(
            name: "PreviewStack",
            type: .dynamic,
            targets: ["CoreLocation", "CoreGraphics", "SwiftUI", "MapKit", "Combine", "UIKit", "PreviewRuntime"]
        ),
        .library(name: "ClearAirLike", targets: ["ClearAirLike"]),
        .library(name: "ClearAirLikeMap", targets: ["ClearAirLikeMap"]),
        .library(name: "ComponentGallery", targets: ["ComponentGallery"]),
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
            name: "CoreGraphics",
            path: "Sources/CoreGraphicsStub",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "SwiftUI",
            dependencies: ["SwiftUIMacros", "CoreGraphics", "Combine"],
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
            dependencies: ["SwiftUI", "CoreLocation", "CoreGraphics"],
            path: "Sources/MapKitStub",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "Combine",
            path: "Sources/CombineStub",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "UIKit",
            dependencies: ["CoreGraphics"],
            path: "Sources/UIKitStub",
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
        .target(
            name: "ComponentGallery",
            dependencies: ["SwiftUI", "Combine", "CoreLocation"],
            path: "Samples/ComponentGallery",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "SwiftUITests",
            dependencies: ["SwiftUI", "PreviewRuntime", "Combine", "CoreLocation", "UIKit", "CoreGraphics"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
