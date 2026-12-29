// swift-tools-version: 6.0

import PackageDescription

/// The iOS side of `@turystack/native-i18n`: react-i18n's labels and error words for SwiftUI.
///
/// The manifest sits at the package root, where a consumer by git finds it (and so its identity is
/// `native-i18n`, not the `ios` of native-ui's own package); the sources are under `ios/`.
/// `ios/Sources/NativeI18n/Generated` and `Resources/Localizable.xcstrings` come from
/// `scripts/generate.mjs`; the rest is written here. `NativeUI` depends on it and re-exports it.
let package = Package(
    name: "NativeI18n",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "NativeI18n", targets: ["NativeI18n"]),
    ],
    targets: [
        .target(
            name: "NativeI18n",
            path: "ios/Sources/NativeI18n",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "NativeI18nTests",
            dependencies: ["NativeI18n"],
            path: "ios/Tests/NativeI18nTests"
        ),
    ]
)
