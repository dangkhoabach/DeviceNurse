@testable import DeviceNurseReaders
import DeviceNurseCore
import Foundation
import Testing

/// These run on whatever Mac runs the tests, a virtual one without a battery included: they ask
/// that every line comes back and is possible, not that it has a certain value.
struct ScanTests {
    @Test func everyLineComesBackOnce() async {
        var lines: [Line] = []
        for await (group, found) in Scan.run() {
            #expect(found.allSatisfy { $0.id.group == group })
            lines += found
        }
        #expect(lines.map(\.id.rawValue).sorted() == CheckID.allCases.filter { !$0.isNotedByTest }.map(\.rawValue).sorted())
        // Nothing is good before somebody tried it.
        #expect(lines.filter { $0.id.isHandsOn }.allSatisfy { if case .value = $0.reading { false } else { true } })

        func number(_ id: CheckID) -> Double? { lines.first { $0.id == id }?.reading.number }
        for id in CheckID.allCases where id.unit == .percent { if let value = number(id) { #expect((0...255).contains(value), "\(id)") } }
        for id in CheckID.allCases where id.unit == .celsius { if let value = number(id) { #expect((1...150).contains(value), "\(id)") } }
        #expect(number(.memory) ?? 0 >= 4e9)
        #expect(number(.performanceCores) ?? 0 >= 1)
        #expect(number(.driveFree) ?? 0 > 0)
        #expect(lines.first { $0.id == .systemVersion }?.reading.text?.contains("(") == true)
    }
}

/// Reading over connections that stay open has to give new values, and no other kind than the scan does.
struct VitalsMonitorTests {
    @Test func readsAgainAndAgain() {
        let monitor = VitalsMonitor(), all = (0..<3).map { _ in monitor.read() }
        for vitals in all {
            if let celsius = vitals.celsius { #expect((1...150).contains(celsius)) }
            if let rpm = vitals.rpm { #expect((0...20_000).contains(rpm)) }
            if let charge = vitals.charge { #expect((0...100).contains(charge)) }
        }
        #expect(Set(all.map { $0.celsius == nil }).count == 1 && Set(all.map { $0.charge }).count <= 2)
        #expect(bootDate.map { $0 < .now } == true)
    }
}

struct ToolTests {
    @Test func aMissingToolIsMissing() async {
        guard case .failed(.missing) = await Tool("/usr/bin/no-such-tool").run() else { Issue.record("expected missing"); return }
    }

    @Test func aSlowToolIsStopped() async {
        let start = ContinuousClock.now
        guard case .failed(.timedOut) = await Tool("/bin/sleep", "20").run(within: 0.3) else { Issue.record("expected a timeout"); return }
        #expect(.now - start < .seconds(5))
    }

    /// The shell is gone at once, the program it started still holds the pipe.
    @Test func aLeftoverProgramDoesNotHoldTheScan() async {
        let start = ContinuousClock.now
        guard case .failed(.timedOut) = await Tool("/bin/sh", "-c", "sleep 6 & exit 0").run(within: 0.3) else { Issue.record("expected a timeout"); return }
        #expect(.now - start < .seconds(4))
    }

    @Test func aLongAnswerArrivesWhole() async {
        guard case .text(let text) = await Tool("/usr/bin/seq", "1", "100000").run() else { Issue.record("expected text"); return }
        #expect(text.hasSuffix("\n100000\n"))
    }

    @Test func anAnswerNobodyKnowsIsNotUnderstood() async {
        #expect(await Tool("/bin/echo", "perhaps").run().reading(ToolAnswer.fileVault) == .unreadable(.notUnderstood))
    }
}

struct LocksReaderTests {
    private func file(_ data: Data) throws -> String {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try data.write(to: url)
        return url.path
    }

    @Test func aHostsFileWithAnOddByteIsStillRead() throws {
        let path = try file(Data([0xFF, 0x0A]) + Data("0.0.0.0 iprofiles.apple.com\n".utf8))
        defer { try? FileManager.default.removeItem(atPath: path) }
        #expect(LocksReader.blockedServers(in: path) == .number(1))
    }

    @Test func whatMayNotBeReadIsNotClean() throws {
        let path = try file(Data("0.0.0.0 iprofiles.apple.com\n".utf8))
        defer { try? FileManager.default.removeItem(atPath: path) }
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
        #expect(LocksReader.blockedServers(in: path) == .unreadable(.noPermission))
        #expect(LocksReader.traces(in: "/no/such/folder") == .unreadable(.missing))
    }

    @Test func findMyIsOnlyKnownFromItsFile() throws {
        func plist(_ content: [String: Any]) throws -> String {
            try file(PropertyListSerialization.data(fromPropertyList: content, format: .binary, options: 0))
        }
        let on = try plist(["FMMEnabled": 1]), off = try plist(["FMMEnabled": false]), broken = try file(Data("?".utf8))
        defer { for path in [on, off, broken] { try? FileManager.default.removeItem(atPath: path) } }
        #expect(LocksReader.findMy(in: on) == .flag(true))
        #expect(LocksReader.findMy(in: off) == .flag(false))
        #expect(LocksReader.findMy(in: broken) == .unreadable(.notUnderstood))
        #expect(LocksReader.findMy(in: "/no/such/file") == .unreadable(.missing))
    }
}

struct SMCTests {
    private func code(_ name: String) -> UInt32 { name.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    @Test func decodesEveryKnownFormat() {
        #expect(SMC.decode([0x00, 0x00, 0xDE, 0x41], type: code("flt ")) == 27.75)
        #expect(SMC.decode([0x2D, 0x80], type: code("sp78")) == 45.5)
        #expect(SMC.decode([0x1F, 0x40], type: code("fpe2")) == 2_000)
        #expect(SMC.decode([2], type: code("ui8 ")) == 2)
        #expect(SMC.decode([1, 2], type: code("flt ")) == nil)
        #expect(SMC.decode([1, 2], type: code("what")) == nil)
    }
}

struct IncidentsReaderTests {
    /// A folder like the one of macOS, that is gone afterwards.
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "reports-\(UUID().uuidString)")
        defer {
            chmod(folder.path, 0o755)
            try? FileManager.default.removeItem(at: folder)
        }
        try FileManager.default.createDirectory(at: folder.appending(path: "Retired"), withIntermediateDirectories: true)
        try body(folder)
    }

    private func crash(_ index: Int) -> Data {
        Data("{\"app_name\":\"App \(index % 40)\",\"timestamp\":\"2026-03-04 08:\(10 + index % 50):\(10 + index / 50 % 50).00 +0700\",\"bug_type\":\"309\"}\n".utf8) + Data(repeating: 32, count: 60_000)
    }

    @Test func aThousandReportsTakeLessThanASecond() throws {
        try withFolder { folder in
            for index in 0..<1_000 { try crash(index).write(to: folder.appending(path: (index % 2 == 0 ? "Retired/" : "") + "App \(index)-2026-03-04-08\(10 + index % 50)00.ips")) }
            let clock = ContinuousClock()
            var log: IncidentLog?
            let time = clock.measure { log = IncidentsReader.read(system: folder, own: folder.appending(path: "nothing")) }
            print("1,000 reports in \(time)")
            #expect(log?.incidents.count == 1_000 && log?.failure == nil)
            #expect(log?.start == Incident.date(inName: "2026-03-04-081000"))
            #expect(time < .seconds(1))
        }
    }

    @Test func aPanicOfThreeMegabytesOpensAtOnce() throws {
        let stacks = Dictionary(uniqueKeysWithValues: (0..<900).map { ("\($0)", ["procname": "process", "frames": Array(repeating: [1_234_567, 89], count: 220)] as [String: Any]) })
        let body = try JSONSerialization.data(withJSONObject: ["panicString": "panic(cpu 0 caller 0x1): \"error\" @ApplePlatformErrorHandler.cpp:1\n", "processByPid": stacks])
        #expect(body.count > 2_500_000)
        let data = Data("{\"bug_type\":\"210\"}\n".utf8) + body
        let time = ContinuousClock().measure { #expect(IncidentDetails(.panic, data)?.cause == .hardware) }
        print("a panic of \(data.count) bytes in \(time)")
        // Three times what is asked for, as the Macs that build in the cloud are slow.
        #expect(time < .milliseconds(150))
    }

    /// Throwing the report of a panic away does not make it undone, and it does not count twice while the report is there.
    @Test func aPanicWhoseReportIsGoneStillCounts() throws {
        try withFolder { folder in
            let name = "panic-full-2026-03-04-222022.0002.panic", nothing = folder.appending(path: "nothing")
            try Data("{\"log_path\":\"\\/Library\\/Logs\\/DiagnosticReports\\/\(name)\",\"panic_string\":\"panic(cpu 0)\"}".utf8).write(to: folder.appending(path: Incident.panicNote))
            #expect(IncidentsReader.read(system: folder, own: nothing).incidents.map(\.kind) == [.panic])
            let report = folder.appending(path: "Retired/" + name)
            try Data("{\"bug_type\":\"210\",\"timestamp\":\"2026-03-04 22:20:22.00 +0700\"}\n{}".utf8).write(to: report)
            #expect(IncidentsReader.read(system: folder, own: nothing).incidents.map(\.file.lastPathComponent) == [name])
        }
    }

    @Test func aFolderNobodyMayReadIsNotAnEmptyOne() throws {
        try withFolder { folder in
            #expect(IncidentsReader.read(system: folder, own: folder) == IncidentLog([], start: nil))
            chmod(folder.path, 0)
            #expect(IncidentsReader.read(system: folder, own: folder.appending(path: "nothing")).failure == .noPermission)
        }
    }
}
