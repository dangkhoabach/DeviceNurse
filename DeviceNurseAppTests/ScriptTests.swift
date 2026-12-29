import DeviceNurseCore
import DeviceNurseReaders
import Foundation
import Testing
@testable import DeviceNurse

/// The script for the Terminal has to say what the app says, in the same words.
@MainActor
@Suite(.serialized) final class ScriptTests {
    private static let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../scripts/devicenurse.sh").standardizedFileURL
    /// What the script reads, in its order.
    private static let lines: [CheckID] = [
        .activationLock, .mdmEnrollment, .automatedEnrollment, .enrollmentTraces, .blockedAppleServers, .managedProfiles, .otherProfiles, .findMy, .fileVault,
        .systemIntegrity, .secureBoot, .signedSystemVolume, .batteryCapacity, .batteryCycles, .batteryCondition, .driveSMART, .panics, .restarts,
    ]

    /// The Macs made for the test that ran.
    private var folders: [URL] = []

    private func script(_ stage: Stage) throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "script-\(UUID().uuidString)")
        folders.append(folder)
        return try stage.script(in: folder)
    }

    deinit { for folder in folders { try? FileManager.default.removeItem(at: folder) } }

    private func run(_ script: URL, _ arguments: String...) throws -> String {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [script.path] + arguments
        process.standardOutput = output
        // A file: a tool that hangs would keep a pipe open.
        let complaints = URL.temporaryDirectory.appending(path: "script-\(UUID().uuidString).log")
        try Data().write(to: complaints)
        defer { try? FileManager.default.removeItem(at: complaints) }
        process.standardError = try FileHandle(forWritingTo: complaints)
        try process.run()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        let errors = try String(contentsOf: complaints, encoding: .utf8)
        #expect(process.terminationStatus != 0 || errors.isEmpty, "\(errors)")
        return String(decoding: data, as: UTF8.self) + errors
    }

    /// Holds every line of the script, its answer and its numbers against those of the app.
    private func compare(_ script: URL, _ readings: [CheckID: Reading], sameAnswer: Bool = true, source: SourceLocation = #_sourceLocation) throws {
        let board = Board(Dictionary(grouping: readings.map { Line($0, $1) }, by: \.id.group), purpose: .buying)
        for language in AppLocale.allCases {
            let output = try run(script, "--lang", language.rawValue)
            AppLocale.speaking(language) {
                for id in Self.lines {
                    let line = Line(id, readings[id]!), start = "  \(board.judgement(id)?.verdict?.sign ?? "·") \(Wording.name(id)) "
                    let value = output.split(separator: "\n").first { $0.hasPrefix(start) }?.dropFirst(start.count).drop { $0 == " " } ?? ""
                    #expect(value == Wording.value(line) || value.hasPrefix(Wording.value(line) + " ("), "\(id) in \(language): \(output)", sourceLocation: source)
                }
                let counts = [Verdict.problem, .worthALook, .good, .untested].map { "\($0.sign) \(board.count($0)) \(Wording.name($0))" }.joined(separator: " · ")
                #expect(output.contains("\n\(counts)\n"), "\(counts): \(output)", sourceLocation: source)
                if sameAnswer { #expect(output.contains("\n\(Wording.headline(board, isReading: false))\n"), "\(output)", sourceLocation: source) }
            }
        }
    }

    @Test func theLimitsAreThoseOfTheApp() throws {
        let text = try String(contentsOf: Self.file, encoding: .utf8)
        let limits = text.matches(of: /(?m)^(\w+)=(\d+)$/).map { (String($0.output.1), Double($0.output.2)) }
        #expect(limits.count == 4)
        for (name, value) in limits { #expect(Threshold(rawValue: name)?.value == value, "\(name)") }
    }

    /// The real tools on the real Mac, whatever it is.
    @Test func itSaysTheSameAboutThisMac() async throws {
        var readings: [CheckID: Reading] = [:]
        for await (_, lines) in Scan.run() { for line in lines where Self.lines.contains(line.id) || line.id == .virtualMachine { readings[line.id] = line.reading } }
        if readings[.virtualMachine] == .flag(false) { readings[.virtualMachine] = nil }
        try compare(Self.file, readings, sameAnswer: readings[.virtualMachine] == nil)
    }

    @Test func aFreeMac() throws {
        try compare(try script(Stage()), Self.free)
    }

    private static let free: [CheckID: Reading] = [
        .activationLock: .flag(false), .mdmEnrollment: .flag(false), .automatedEnrollment: .flag(false), .enrollmentTraces: .number(0), .blockedAppleServers: .number(0),
        .managedProfiles: .number(0), .otherProfiles: .number(0), .findMy: .flag(false), .fileVault: .flag(false), .systemIntegrity: .flag(true), .secureBoot: .flag(true),
        .signedSystemVolume: .flag(true), .batteryCapacity: .number(100), .batteryCycles: .number(12), .batteryCondition: .text("good"), .driveSMART: .flag(true),
        .panics: .number(0), .restarts: .number(0),
    ]

    @Test func aMacWithEverythingWrong() throws {
        var stage = Stage()
        stage.lock = "activation_lock_enabled"
        stage.enrollment = "Enrolled via DEP: Yes\nMDM enrollment: Yes (User Approved)\nMDM server: https://mdm.example.com\n"
        stage.traces = [".cloudConfigRecordFound", ".cloudConfigHasActivationRecord", ".cloudConfigTimerCheck"]
        stage.hosts = "127.0.0.1 localhost\n# 0.0.0.0 albert.apple.com\n0.0.0.0 iprofiles.apple.com MDMEnrollment.apple.com # why\n0.0.0.0\tiprofiles.apple.com\n"
        stage.profiles = [
            ["_name": "Setup", "spconfigprofile_install_source": "Manual", "_items": [["_name": "com.apple.mdm"]]], ["_name": "Wi-Fi", "spconfigprofile_install_source": "MDM"],
            ["_name": "Fonts", "spconfigprofile_install_source": "Manual"], ["_name": "", "spconfigprofile_install_source": "ScreenTime"],
            ["_name": "", "spconfigprofile_install_source": "Manual", "spconfigprofile_profile_identifier": "a.digital_health_restrictions.b"],
        ]
        stage.findMy = true
        stage.vault = "FileVault is On."
        stage.integrity = "System Integrity Protection status: enabled (Custom Configuration).\n\nConfiguration:\n\tKext Signing: disabled\n"
        stage.volume = "Authenticated Root status: disabled\n"
        stage.startup = "Reduced Security"
        stage.battery = ["CycleCount": 1_012, "DesignCycleCount9C": 1_000, "BatteryInstalled": true, "BatteryData": ["NominalChargeCapacity": 4_998, "DesignCapacity": 6_249]]
        stage.condition = "Service Recommended"
        stage.smart = "Failing"
        stage.reports = [
            ("Kernel_A.panic", "210", -3_600), ("ResetCounter-A.diag", "115", -3_500), ("Retired/Kernel_B.panic", "210", -86_400 * 12), ("Kernel_C.ips", "210", -86_400 * 29),
            ("ResetCounter-B.diag", "115", -86_400 * 5), ("ResetCounter-C.diag", "115", -86_400 * 31), ("Kernel_D.panic", "210", -86_400 * 31), ("App.ips", "309", -60),
        ]
        try compare(try script(stage), [
            .activationLock: .flag(true), .mdmEnrollment: .flag(true), .automatedEnrollment: .flag(true), .enrollmentTraces: .number(2), .blockedAppleServers: .number(2),
            .managedProfiles: .number(2), .otherProfiles: .number(1), .findMy: .flag(true), .fileVault: .flag(true), .systemIntegrity: .flag(false), .secureBoot: .flag(false),
            .signedSystemVolume: .flag(false), .batteryCapacity: .number(4_998 / 62.49), .batteryCycles: .number(1_012), .batteryCondition: .text("service"),
            .driveSMART: .flag(false), .panics: .number(3), .restarts: .number(1),
        ])
    }

    /// Somebody threw the reports away: the note macOS keeps about the last panic still tells of it, until it is there twice.
    @Test func aPanicWhoseReportIsGoneStillCounts() throws {
        var stage = Stage(), readings = Self.free
        readings[.panics] = .number(1)
        let name = Self.panicFile(-86_400 * 2)
        stage.lastPanic = name
        try compare(try script(stage), readings)
        stage.reports = [("Retired/" + name, "210", -86_400 * 2)]
        try compare(try script(stage), readings)
    }

    /// The Mac went down twice within a minute, and only the note about the second time is left.
    @Test func aPanicExplainsOnlyTheRestartNextToIt() throws {
        var stage = Stage(), readings = Self.free
        let day = -86_400.0
        stage.lastPanic = Self.panicFile(day)
        stage.reports = [("ResetCounter-A.diag", "115", day - 62), ("ResetCounter-B.diag", "115", day + 2)]
        (readings[.panics], readings[.restarts]) = (.number(1), .number(1))
        try compare(try script(stage), readings)
        // With both reports it is two panics, and nothing else.
        stage.reports! += [("Kernel_A.panic", "210", day - 64)]
        (readings[.panics], readings[.restarts]) = (.number(2), .number(0))
        try compare(try script(stage), readings)
    }

    /// The name macOS gives the report of a panic so many seconds from now.
    private static func panicFile(_ ago: Double) -> String {
        "panic-full-\(Date.now.addingTimeInterval(ago).formatted(Date.VerbatimFormatStyle(format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)", timeZone: .current, calendar: Calendar(identifier: .gregorian)))).0002.panic"
    }

    /// A tool that never answers, one that says something new, files that are not there: none of it is good, and none of it is zero.
    @Test func whatCannotBeReadIsSaidToBeUnread() throws {
        var stage = Stage()
        (stage.lock, stage.enrollment, stage.integrity, stage.volume, stage.startup) = (nil, "Something new\n", "unknown", "", nil)
        (stage.vault, stage.condition, stage.smart, stage.battery, stage.isLaptop) = (nil, "Odd", "Not Supported", [:], true)
        (stage.traces, stage.hosts, stage.profiles, stage.findMy, stage.reports) = (nil, nil, nil, nil, nil)
        try compare(try script(stage), Dictionary(uniqueKeysWithValues: Self.lines.map { ($0, .unreadable(.missing)) }))
    }

    /// Whoever reads only the last sentence must not take an unread lock for an open one.
    @Test func anUnreadLockIsNotGood() throws {
        var stage = Stage(), readings = Self.free
        stage.lock = nil
        readings[.activationLock] = .unreadable(.missing)
        let script = try script(stage)
        try compare(script, readings)
        #expect(try run(script, "--lang", "en").contains("\nStill unknown: whether this Mac is locked, or belongs to somebody else\n"))

        // Nor does something else that is worth a look hide it.
        stage = Stage()
        (stage.enrollment, stage.findMy) = ("Something new\n", true)
        readings = Self.free
        (readings[.mdmEnrollment], readings[.automatedEnrollment], readings[.findMy]) = (.unreadable(.missing), .unreadable(.missing), .flag(true))
        try compare(try self.script(stage), readings)
    }

    /// No lock chip, no battery, and the numbers of a laptop with Intel where they are kept there.
    @Test func olderMacs() throws {
        var stage = Stage(), readings = Self.free
        (stage.isIntel, stage.lock, stage.startup, stage.battery) = (true, nil, nil, [:])
        for id in [CheckID.activationLock, .secureBoot, .batteryCapacity, .batteryCycles, .batteryCondition] { readings[id] = .notApplicable }
        try compare(try script(stage), readings)

        stage.battery = ["CycleCount": 300, "BatteryInstalled": true, "AppleRawMaxCapacity": 5_003, "DesignCapacity": 6_249]
        (readings[.batteryCapacity], readings[.batteryCycles], readings[.batteryCondition]) = (.number(5_003 / 62.49), .number(300), .text("good"))
        try compare(try script(stage), readings)
    }

    /// macOS Recovery has files of its own, which say nothing about the Mac.
    @Test func recoveryClearsNobody() throws {
        var stage = Stage()
        stage.isRecovery = true
        let output = try run(try script(stage), "--lang", "en")
        #expect(output.contains("\nStill unknown: whether this Mac is locked, or belongs to somebody else\n") && output.contains("Set it up with a network"))
        for name in ["Activation Lock", "Managed by an organization", "Traces of an organization", "Apple servers blocked on this Mac", "Find My", "Secure startup", "Profiles installed by hand", "Kernel panics"] {
            #expect(output.contains("  ? \(name) "), "\(name): \(output)")
        }
        #expect(output.contains("  ✓ Charge cycles") && output.contains("  ✓ The drive’s own health test"))
    }

    @Test func theSerialNumberIsMaskedAndNothingIsOverwritten() throws {
        let script = try self.script(Stage()), saved = script.deletingLastPathComponent().appending(path: "saved.txt").path
        let short = try run(script, "--save", saved)
        #expect(short.contains("••••••E123") && !short.contains("ABCDEFE123"))
        #expect(try String(contentsOfFile: saved, encoding: .utf8) == short && !short.contains("\u{1B}"))
        #expect(try run(script, "--serial").contains("ABCDEFE123"))
        #expect(try run(script, "--save", saved, "--serial").contains(saved) && String(contentsOfFile: saved, encoding: .utf8) == short)
    }
}

/// A Mac made of files: the tools of macOS are replaced by ones that say what is written here.
private struct Stage {
    var lock: String? = "activation_lock_disabled"
    var enrollment = "Enrolled via DEP: No\nMDM enrollment: No\n"
    var traces: [String]? = [".cloudConfigTimerCheck"]
    var hosts: String? = "127.0.0.1 localhost\n255.255.255.255 broadcasthost\n"
    var profiles: [[String: Any]]? = []
    var findMy: Bool? = false
    /// `nil` is a tool that never comes to an end.
    var vault: String? = "FileVault is Off."
    var integrity = "System Integrity Protection status: enabled.\n", volume = "Authenticated Root status: enabled\n"
    var startup: String? = "Full Security"
    var battery: [String: Any] = ["CycleCount": 12, "DesignCycleCount9C": 1_000, "BatteryInstalled": true, "BatteryData": ["NominalChargeCapacity": 6_381, "DesignCapacity": 6_249]]
    var condition = "Good", smart = "Verified"
    /// The name of a report, its kind, and how many seconds ago it was written.
    var reports: [(name: String, kind: String, ago: Double)]? = []
    /// The report the note of macOS about the last panic names.
    var lastPanic: String?
    var isIntel = false, isLaptop = false, isRecovery = false

    /// The script as it is, with the places it looks at moved into a folder of its own.
    func script(in folder: URL) throws -> URL {
        let tools = folder.appending(path: "tools"), logs = folder.appending(path: "logs"), marks = folder.appending(path: "traces")
        func plist(_ value: Any, _ name: String) throws -> String {
            let file = folder.appending(path: name)
            try PropertyListSerialization.data(fromPropertyList: value, format: .xml, options: 0).write(to: file)
            return "cat '\(file.path)'"
        }
        func tool(_ name: String, _ body: String) throws {
            let file = tools.appending(path: name)
            try "#!/bin/bash\n\(body)\n".write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)

        var hardware: [String: Any] = ["_name": "hardware_overview", "machine_name": "MacBook Pro"], data: [[String: Any]] = []
        hardware["activation_lock_status"] = lock
        data.append(["_dataType": "SPHardwareDataType", "_items": [hardware]])
        data.append(["_dataType": "SPiBridgeDataType", "_items": isIntel ? [] : [startup.map { ["_name": "x", "ibridge_secure_boot": $0] } ?? ["_name": "x"]]])
        if let profiles {
            data.append(["_dataType": "SPConfigurationProfileDataType", "_items": [
                ["_name": "spconfigprofile_section_deviceconfigprofiles", "_items": profiles],
                ["_name": "spconfigprofile_section_provprofiles", "_items": [["_name": "An app"]]],
            ]])
        }
        data.append(["_dataType": "SPPowerDataType", "_items": [["_name": "sppower_information"], ["_name": "spbattery_information", "sppower_battery_health_info": ["sppower_battery_health": condition]]]])
        if !isRecovery { try tool("system_profiler", try plist(data, "profile.plist")) }
        try tool("profiles", isRecovery ? "exit 127" : "cat <<'X'\n\(enrollment)X")
        try tool("fdesetup", isRecovery ? "exit 127" : vault.map { "echo '\($0)'" } ?? "exec sleep 20")
        try tool("csrutil", "if [ \"$1\" = authenticated-root ]; then cat <<'X'\n\(volume)\nX\nelse cat <<'X'\n\(integrity)\nX\nfi")
        try tool("diskutil", try plist(["Internal": true, "SMARTStatus": smart, "TotalSize": 500_277_792_768], "drive.plist"))
        try tool("sysctl", "case $2 in hw.optional.arm64) echo \(isIntel ? 0 : 1) ;; kern.hv_vmm_present) echo 0 ;; hw.memsize) echo 17179869184 ;; *) echo Example ;; esac")
        try tool("ioreg", """
        case "$*" in
          *AppleSmartBattery*) \(battery.isEmpty ? ":" : try plist([battery], "battery.plist")) ;;
          *IOPlatformExpertDevice*) echo '    "IOPlatformSerialNumber" = "ABCDEFE123"' ;;
          *IOPMrootDomain*) echo '\(isLaptop ? "\"AppleClamshellState\" = No" : "")' ;;
        esac
        """)

        if let traces {
            try FileManager.default.createDirectory(at: marks, withIntermediateDirectories: true)
            for name in traces { try Data().write(to: marks.appending(path: name)) }
        }
        try hosts?.write(to: folder.appending(path: "hosts"), atomically: true, encoding: .utf8)
        if let findMy { _ = try plist(["FMMEnabled": findMy], "findmy.plist") }
        if let reports {
            try FileManager.default.createDirectory(at: logs.appending(path: "Retired"), withIntermediateDirectories: true)
            if let lastPanic { try #"{"log_path":"\/Library\/Logs\/DiagnosticReports\/\#(lastPanic)","panic_string":"panic(cpu 0)"}"#.write(to: logs.appending(path: ".contents.panic"), atomically: true, encoding: .utf8) }
            for report in reports {
                // Written in another zone than that of this Mac.
                let format = Date.VerbatimFormatStyle(format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits).00 -0330",
                                                      timeZone: TimeZone(secondsFromGMT: -12_600)!, calendar: Calendar(identifier: .gregorian))
                let head = #"{"bug_type":"\#(report.kind)","timestamp":"\#(Date.now.addingTimeInterval(report.ago).formatted(format))","os_version":"macOS"}"#
                try (head + "\n{\"panicString\" : \"x\"}\n").write(to: logs.appending(path: report.name), atomically: true, encoding: .utf8)
            }
        }

        var text = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../scripts/devicenurse.sh"), encoding: .utf8)
        for (place, own) in [("PATH=/usr/bin:/bin:/usr/sbin:/usr/libexec", "PATH=\(tools.path):/usr/bin:/bin:/usr/libexec"), ("/Library/Logs/DiagnosticReports", logs.path),
                             ("/var/db/ConfigurationProfiles/Settings", marks.path), ("/etc/hosts", folder.appending(path: "hosts").path),
                             ("/Library/Preferences/com.apple.FindMyMac.plist", folder.appending(path: "findmy.plist").path), ("-t 10 ", "-t 2 ")] {
            try #require(text.contains(place))
            text = text.replacing(place, with: own)
        }
        let script = folder.appending(path: "devicenurse.sh")
        try text.write(to: script, atomically: true, encoding: .utf8)
        return script
    }
}
