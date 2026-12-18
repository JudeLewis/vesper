// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Vesper",
    // iOS for the iPhone app and keyboard in iPhone/, which use the two libraries below.
    // iOS 18 is the oldest that runs the Bark 3.0 models.
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "VesperCore", targets: ["VesperCore"]),
        .library(name: "VesperSpeech", targets: ["VesperSpeech"]),
        .library(name: "VesperUI", targets: ["VesperUI"]),
    ],
    dependencies: [
        // Speech to text on the device (Parakeet models). `traits: []` leaves out
        // its text-to-speech and speaker parts, which Vesper never uses.
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.18.2", traits: []),
        // Hebrew (SPEC.md 4.14): ivrit.ai's Hebrew Whisper runs through WhisperKit, as Parakeet has no Hebrew.
        // Only its WhisperKit library is used.
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", exact: "1.2.0"),
        // Automatic updates for the Mac app (SPEC.md 10.1): the standard for apps outside the App Store.
        .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.10.1"),
    ],
    targets: [
        // Plain logic with no AppKit, UIKit or audio: tested by `swift test`.
        .target(name: "VesperCore"),
        // The speech model, microphone sound and Apple's on-device AI, shared by the Mac and the iPhone.
        .target(
            name: "VesperSpeech",
            dependencies: [
                "VesperCore", .product(name: "FluidAudio", package: "FluidAudio"), .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        // Screens shared by the Mac and the iPhone (the word list and snippets).
        .target(name: "VesperUI", dependencies: ["VesperCore"]),
        // The Mac menu bar app.
        .executableTarget(
            name: "Vesper",
            dependencies: ["VesperCore", "VesperSpeech", "VesperUI", .product(name: "Sparkle", package: "Sparkle")]
        ),
        .testTarget(name: "VesperCoreTests", dependencies: ["VesperCore", "VesperUI"]),
    ]
)
