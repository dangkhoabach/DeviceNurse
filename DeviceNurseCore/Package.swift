// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeviceNurseCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DeviceNurseCore", targets: ["DeviceNurseCore"]),
        .library(name: "DeviceNurseReaders", targets: ["DeviceNurseReaders"]),
        .library(name: "DeviceNurseLoad", targets: ["DeviceNurseLoad"]),
    ],
    targets: [
        // What a reading is, how text from macOS becomes one, and what it means. Touches no hardware.
        .target(name: "DeviceNurseCore", resources: [.process("Catalog/models.json")]),
        // Reads this Mac: I/O registry, SMC, sensors, and the tools macOS comes with. Reads only.
        .target(name: "DeviceNurseReaders", dependencies: ["DeviceNurseCore"]),
        // Lets the Mac work hard and checks every answer. The drive test in here is the only thing that writes a file.
        .target(name: "DeviceNurseLoad", dependencies: ["DeviceNurseCore", "DeviceNurseReaders"]),
        // Prints every line for this Mac, with how long each part took.
        .executableTarget(name: "readings", dependencies: ["DeviceNurseReaders"]),
        .testTarget(name: "DeviceNurseCoreTests", dependencies: ["DeviceNurseCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "DeviceNurseReadersTests", dependencies: ["DeviceNurseReaders"]),
        .testTarget(name: "DeviceNurseLoadTests", dependencies: ["DeviceNurseLoad"]),
    ]
)
