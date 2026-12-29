#if DEBUG
import AppKit
import DeviceNurseCore

/// Opens a debug build in a state to look at, without touching a setting:
/// `-sample used -page battery -look dark -language vi -size 980x680`,
/// or `-test sound.speakers,sound.camera -permission denied` for a walk through some tests.
@MainActor
enum Rehearsal {
    static func value(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-" + name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }

    static func prepare() {
        if let look = value("look").flatMap(Preferences.Appearance.init) { Preferences.shared.appearance = look }
        if let language = value("language").flatMap(AppLocale.init) { Preferences.shared.language = language }
        if let purpose = value("purpose").flatMap(Purpose.init) { Preferences.shared.purpose = purpose }
        switch value("page") {
        case "settings": Navigation.shared.page = .settings
        case "report": Navigation.shared.page = .report(of: nil)
        case "history": Navigation.shared.page = .history
        default: break
        }
        if let group = value("page").flatMap(CheckGroup.init) { Navigation.shared.page = .group(group) }
        if let tests = value("test") { HandsOn.shared.start(tests.split(separator: ",").compactMap { CheckID(rawValue: String($0)) }) }
        if let line = value("open").flatMap(CheckID.init) { Navigation.shared.open = [line] }
        Navigation.shared.sheet = value("sheet").flatMap(Navigation.Sheet.init)
    }

    /// Earlier checks of the invented Mac, a third and two thirds of a year ago.
    static var history: [CheckRecord]? {
        guard value("history") != nil else { return nil }
        return [("good", 120.0), ("used", 243)].map { kind, days in
            CheckRecord(date: .now - days * 86_400, appVersion: "1.0", purpose: .owning, lines: sample(kind).values.flatMap(\.self)).masked()
        }
    }

    static func arrange(_ window: NSWindow) {
        guard let size = value("size")?.split(separator: "x").compactMap({ Double($0) }), size.count == 2 else { return }
        // Kept out of Stage Manager, which would make it a thumbnail.
        window.collectionBehavior = [.stationary, .canJoinAllSpaces]
        DispatchQueue.main.async { window.setContentSize(NSSize(width: size[0], height: size[1])) }
    }

    /// An invented Mac: `used` has something wrong with it, `reading` stays half read, in `tried` somebody went through some tests, `desktop` has no battery.
    static func sample(_ kind: String) -> [CheckGroup: [Line]] {
        var lines: [Line] = [
            Line(.activationLock, .flag(kind == "used" || kind == "reading")), Line(.mdmEnrollment, .flag(false)), Line(.automatedEnrollment, .flag(false)), Line(.enrollmentTraces, .number(0)),
            Line(.blockedAppleServers, .number(0)), Line(.managedProfiles, .number(0)), Line(.otherProfiles, .number(kind == "used" ? 1 : 0)), Line(.screenTimeProfiles, .number(0)),
            Line(.findMy, .flag(false)), Line(.fileVault, .unreadable(.timedOut)), Line(.systemIntegrity, .flag(true)), Line(.secureBoot, .flag(true)),
            Line(.signedSystemVolume, .flag(true)), Line(.userAccounts, .number(1)),
            Line(.modelName, .text("MacBook Pro (14-inch, Nov 2023)")), Line(.modelIdentifier, .text("Mac15,6")), Line(.partNumber, .text("MRX33LL/A")), Line(.salesRegion, .text("LL/A")),
            Line(.serialNumber, .text("EXAMPLE123")), Line(.chip, .text("Apple M3 Pro")), Line(.performanceCores, .number(5)), Line(.efficiencyCores, .number(6)), Line(.graphics, .text("Apple M3 Pro")),
            Line(.graphicsCores, .number(14)), Line(.memory, .number(38_654_705_664.0)), Line(.memoryKind, .text("LPDDR5, Micron")), Line(.systemVersion, .text("27.3 (26C62)")),
            Line(.newestSystem, .number(27)), Line(.virtualMachine, .flag(false)),
            Line(.driveModel, .text("APPLE SSD AP0512Z")), Line(.driveSize, .number(500_277_792_768.0)), Line(.driveFree, .number(212_000_000_000.0)), Line(.driveSMART, .flag(true)), Line(.driveWear, .number(4)),
            Line(.driveSpare, .number(100)), Line(.driveWarnings, .text("none")), Line(.driveMediaErrors, .number(0)), Line(.driveWritten, .number(48_300_000_000_000.0)), Line(.driveRead, .number(91_000_000_000_000.0)),
            Line(.drivePowerOnHours, .number(1_840)), Line(.drivePowerCycles, .number(402)), Line(.driveUnsafeShutdowns, .number(12)), Line(.driveTemperature, .number(38)),
            Line(.wifi, .flag(true)), Line(.wifiSignal, .number(-57)), Line(.wifiNoise, .number(-93)), Line(.wifiRate, .number(1_200)), Line(.wifiStandard, .text("802.11ax")),
            Line(.bluetooth, kind == "used" ? .unreadable(.switchedOff) : .flag(true)),
            Line(.screenPixels, .text("3024 × 1964")), Line(.screenSize, .number(14.2)), Line(.screenRate, .number(120)), Line(.screenHDR, .flag(true)),
            Line(.keyboardLayout, .text("ansi")), Line(.portList, .text("USB-C 1, USB-C 2, USB-C 3, HDMI, MagSafe 3, SD Card")),
            Line(.temperatureSensors, .number(45)), Line(.hottestSensor, .number(43.2)), Line(.fans, .number(2)), Line(.fanSpeed, .number(0)), Line(.fanTopSpeed, .number(6_800)),
            Line(.lidAngle, .number(110)), Line(.ambientLight, .number(163)), Line(.liquidInPort, .flag(false)),
        ]
        let battery: [(CheckID, Reading)] = [
            (.batteryCapacity, .number(kind == "used" ? 78.4 : 96)), (.batteryCycles, .number(kind == "used" ? 1_012 : 143)), (.batteryDesignCycles, .number(1_000)), (.batteryCharge, .number(64)),
            (.charger, .text("70W USB-C Power Adapter")), (.chargerPower, .number(70)), (.batterySystemCapacity, .number(kind == "used" ? 78 : 96)), (.batteryCondition, .text("good")), (.batteryTemperature, .number(31.4)),
        ]
        // What somebody has tried in the kind `tried`: some of it is fine, a dot is not, and the sound is still open.
        let tried: [CheckID: Reading] = kind != "tried" ? [:] : [
            .screenSpots: .flag(false), .screenEvenness: .flag(true), .screenSmoothness: .flag(true), .screenMeasuredRate: .number(120), .screenBrightnessKeys: .unreadable(.skipped),
            .keys: .flag(true), .keysAnswered: .text("65/65"), .faultyKeys: .number(2), .keyboardBacklight: .flag(true), .trackpad: .flag(true), .trackpadArea: .number(98.3), .touchID: .unreadable(.notSetUp),
            .camera: .unreadable(.notAllowed), .ports: .flag(true), .portsAnswered: .text("USB-C 1, USB-C 2, USB-C 3, MagSafe 3"), .lidMovement: .flag(true), .lightChange: .flag(true),
        ]
        lines += CheckID.allCases.filter { $0.isHandsOn || tried[$0] != nil }.map { Line($0, tried[$0] ?? .unreadable(.notTried), source: tried[$0] == nil ? .machine : .person) }
        lines += battery.map { Line($0.0, kind == "desktop" ? .notApplicable : $0.1) }
        let groups = Dictionary(grouping: lines, by: \.id.group)
        return kind == "reading" ? groups.filter { [.locks, .sensors].contains($0.key) } : groups
    }
}
#endif
