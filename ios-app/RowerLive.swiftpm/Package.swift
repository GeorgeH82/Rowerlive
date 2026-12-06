// swift-tools-version: 5.9

// Opens in Swift Playgrounds on iPad (no Mac needed) and in Xcode on a Mac.
// If Playgrounds complains about this file, open App Settings > Capabilities
// and add "Bluetooth" there instead; it rewrites this file for you.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "RowerLive",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "RowerLive",
            targets: ["AppModule"],
            bundleIdentifier: "com.george.rowerlive",
            displayVersion: "0.1",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .boat),
            accentColor: .presetColor(.teal),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ],
            capabilities: [
                .bluetoothAlways(purposeString: "RowerLive connects to your rower over Bluetooth to show live stroke rate, pace, distance and power.")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
