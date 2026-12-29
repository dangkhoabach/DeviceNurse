@testable import DeviceNurseCore
import Foundation
import Testing

struct IncidentTests {
    /// Reports as macOS 27 writes them, with invented names, numbers and moments.
    static let panicString = """
    panic(cpu 0 caller 0xfffffe0011112222): "AMCC0 DCS GROUP 0 CHANNEL 0 error: INTSTS 0x00000008" @AppleH15PlatformErrorHandler.cpp:3374
    Debugger message: panic
    OS version: 26C62
    """
    static func panic(_ text: String = panicString, key: String = "panicString") -> Data {
        let body = try! JSONSerialization.data(withJSONObject: [key: text, "product": "Mac15,6", "bug_type": "210"])
        return Data("{\"bug_type\":\"210\",\"timestamp\":\"2026-03-04 22:20:22.00 +0700\",\"os_version\":\"macOS 27.3 (26C62)\"}\n".utf8) + body
    }
    static let restart = Data("""
    {"os_version":"macOS 27.3 (26C62)","bug_type":"115","timestamp":"2026-03-04 22:20:24.00 +0700","name":"Reset count"}
    Date: 2026-03-04 22:20:24.75 +0700
    Reset count: 1
    Boot failure count: 0
    Boot faults: wdog,reset_in_1
    Boot stage: 0x0
    """.utf8)
    static func crash(_ app: String, simulated: Int? = nil) -> Data {
        Data("""
        {"app_name":"\(app)","timestamp":"2026-03-04 08:01:02.00 +0000","app_version":"2.1",\(simulated.map { "\"is_simulated\":\($0)," } ?? "")"bug_type":"309","name":"\(app)"}
        {"procName":"\(app)","procPath":"/Applications/\(app).app","bundleInfo":{"CFBundleShortVersionString":"2.1"},
        "exception":{"type":"EXC_BREAKPOINT","signal":"SIGTRAP"},"termination":{"indicator":"Trace/BPT trap: 5"},"asi":{"libswiftCore.dylib":["Index out of range"]}}
        """.utf8)
    }
    static let hang = Data("""
    Date/Time:        2026-03-04 07:42:56.850 +0700
    End time:         2026-03-04 07:43:48.440 +0700
    OS Version:       macOS 27.3 (Build 26C62)
    Architecture:     arm64e
    Data Source:      Stackshots

    Command:          Example Editor
    Path:             /Applications/Example Editor.app
    Version:          4.0 (120)

    Event:            hang
    Duration:         51.59s
    """.utf8)

    private func incident(_ data: Data, _ name: String) -> Incident? { Incident(head: data.prefix(Incident.headLength), file: URL(filePath: "/reports/\(name)")) }
    private func moment(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

    /// What macOS keeps of the last panic after its report is gone.
    static let note = Data(#"{"files_to_attach":["\/Library\/Logs\/DiagnosticReports\/panic-full-2026-03-04-222022.0002.panic"],"log_path":"\/Library\/Logs\/DiagnosticReports\/panic-full-2026-03-04-222022.0002.panic","panic_string":"panic(cpu 0 caller 0x1): \"AMCC0 error\" @AppleH15PlatformErrorHandler.cpp:3374\nDebugger message: panic\n"}"#.utf8)

    @Test func theNoteAboutAPanicCounts() throws {
        #expect(Incident.panicFile(named: String(decoding: Self.note, as: UTF8.self)) == "panic-full-2026-03-04-222022.0002.panic")
        let panic = try #require(incident(Self.note, Incident.panicNote))
        #expect(panic.kind == .panic && panic.date == Incident.date(inName: "2026-03-04-222022"))
        let details = try #require(IncidentDetails(.panic, Self.note))
        #expect(details.cause == .hardware && details.excerpt == "panic(cpu 0 caller 0x1): \"AMCC0 error\" @AppleH15PlatformErrorHandler.cpp:3374")
        #expect(incident(Data("{}".utf8), Incident.panicNote) == nil)
    }

    @Test func everyKindIsKnown() throws {
        let panic = try #require(incident(Self.panic(), "panic-full-2026-03-04-222022.0002.panic"))
        #expect(panic.kind == .panic && panic.app == nil)
        #expect(try panic.date == moment("2026-03-04T15:20:22Z"))
        #expect(incident(Self.restart, "ResetCounter-2026-03-04-222024.diag")?.kind == .restart)
        let crash = try #require(incident(Self.crash("Example"), "Example-2026-03-04-080102.ips"))
        #expect(crash.kind == .crash && crash.app == "Example")
        #expect(try crash.date == moment("2026-03-04T08:01:02Z"))
        let hang = try #require(incident(Self.hang, "Example Editor_2026-03-04-074348_Mac.hang"))
        #expect(hang.kind == .hang && hang.app == "Example Editor")
        #expect(try hang.date == moment("2026-03-04T00:42:56Z"))
    }

    /// An older panic is plain text, and its moment is only in its name.
    @Test func aPanicWithoutAHeaderCounts() throws {
        let data = Data("*** Panic Report ***\npanic(cpu 2 caller 0xffffff8011112222): \"Machine Check at 0xffffff8012345678\"\n".utf8)
        let panic = try #require(incident(data, "Kernel_2026-03-04-222022_Mac.panic"))
        #expect(panic.date == Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 4, hour: 22, minute: 20, second: 22)))
        #expect(IncidentDetails(.panic, data)?.cause == .hardware)
    }

    @Test func whatIsNoIncidentIsLeftOut() {
        #expect(incident(Self.crash("Example", simulated: 1), "ExcUserFault_Example-2026-03-04-080102.ips") == nil)
        #expect(incident(Self.crash("Example", simulated: 0), "Example-2026-03-04-080102.ips") != nil)
        #expect(incident(Data(#"{"bug_type":"298","timestamp":"2026-03-04 08:01:02.00 +0000"}"#.utf8), "JetsamEvent-2026-03-04-080102.ips") == nil)
        #expect(incident(Data("Date/Time:        2026-03-04 07:42:56.850 +0700\nCommand: lsd\nEvent:            disk writes\n".utf8), "lsd_2026-03-04-074256_Mac.diag") == nil)
        #expect(incident(Data(#"{"files_to_attach":[]}"#.utf8), ".contents.panic") == nil)
        #expect(incident(Data(), "empty.ips") == nil && incident(Data([0xFF, 0xFE, 0x00]), "odd.diag") == nil)
    }

    @Test func aDamagedReportHasNoDetails() {
        #expect(IncidentDetails(.panic, Data("{}".utf8)) == nil)
        #expect(IncidentDetails(.crash, Self.crash("Example").dropLast(9)) == nil)
        #expect(IncidentDetails(.restart, Data())?.cause == .unknown)
    }

    @Test func theCauseIsReadAndNotGuessed() {
        func cause(_ text: String) -> IncidentDetails.Cause? { IncidentDetails(.panic, Self.panic(text))?.cause }
        #expect(cause(Self.panicString) == .hardware)
        #expect(cause("panic(cpu 1 caller 0x1): userspace watchdog timeout: no successful checkins from WindowServer\n") == .stoppedAnswering)
        let driver = "panic(cpu 1 caller 0x1): Kernel trap at 0x2\nBacktrace\n      Kernel Extensions in backtrace:\n         com.apple.iokit.IOUSBHostFamily(1.2)[A]@0x1->0x2\n            dependency: com.apple.driver(1)[B]@0x1\n         com.example.driver(3.1)[C]@0x3->0x4\nBSD process name: kernel_task\n"
        #expect(cause(driver) == .kernelExtension("com.example.driver"))
        #expect(IncidentDetails(.panic, Self.panic(driver))?.excerpt == "panic(cpu 1 caller 0x1): Kernel trap at 0x2\ncom.example.driver")
        // The word further down in the report is not what the panic is about.
        #expect(cause("panic(cpu 1 caller 0x1): Kernel trap at 0x2\nlast loaded kext: AppleH15PlatformErrorHandler\n") == .unknown)
        #expect(IncidentDetails(.panic, Self.panic("panic(cpu 1 caller 0x1): Kernel trap\n", key: "macOSPanicString"))?.cause == .unknown)
        #expect(IncidentDetails(.restart, Self.restart) == IncidentDetails(.restart, Self.restart) && IncidentDetails(.restart, Self.restart)?.cause == .stoppedAnswering)
        #expect(IncidentDetails(.restart, Self.restart)?.excerpt == "Boot faults: wdog,reset_in_1")
    }

    @Test func theExcerptIsWhatIsWorthReading() {
        #expect(IncidentDetails(.crash, Self.crash("Example"))?.excerpt == "Example 2.1\nEXC_BREAKPOINT, SIGTRAP\nTrace/BPT trap: 5\nIndex out of range")
        #expect(IncidentDetails(.hang, Self.hang)?.excerpt == "Command:          Example Editor\nVersion:          4.0 (120)\nEvent:            hang\nDuration:         51.59s")
    }

    // MARK: - The log

    private static let now = Date(timeIntervalSince1970: 1_767_000_000)
    private static func made(_ kind: Incident.Kind, _ daysAgo: Double, _ app: String? = nil, _ name: String = UUID().uuidString) -> Incident {
        Incident(kind: kind, date: now - daysAgo * 86_400, app: app, file: URL(filePath: "/reports/\(name)"))
    }

    @Test func aPanicAndItsRestartAreOne() {
        let panic = Self.made(.panic, 2), echo = Incident(kind: .restart, date: panic.date + 2, app: nil, file: URL(filePath: "/a")), other = Self.made(.restart, 1)
        #expect(IncidentLog([echo, panic, other], start: nil).incidents == [other, panic])
        // An app that crashes twice within a second crashed twice.
        #expect(IncidentLog([Self.made(.crash, 1, "A"), Self.made(.crash, 1, "A")], start: nil).incidents.count == 2)
    }

    /// The Mac went down twice within a minute, and one of the two reports is gone.
    @Test func aPanicExplainsOnlyTheRestartNextToIt() {
        func after(_ seconds: Double, _ kind: Incident.Kind) -> Incident { Incident(kind: kind, date: Self.now + seconds, app: nil, file: URL(filePath: "/\(kind)\(seconds)")) }
        let first = after(0, .panic), firstEcho = after(2, .restart), second = after(64, .panic), secondEcho = after(66, .restart)
        #expect(IncidentLog([firstEcho, secondEcho, second], start: nil).incidents == [second, firstEcho])
        #expect(IncidentLog([secondEcho, firstEcho, first], start: nil).incidents == [secondEcho, first])
        #expect(IncidentLog([secondEcho, firstEcho, second, first], start: nil).incidents == [second, first])
        #expect(IncidentLog([second, first, secondEcho], start: nil).incidents == [second, first])
        #expect(IncidentLog([first, after(299, .restart)], start: nil).incidents.count == 1 && IncidentLog([first, after(300, .restart)], start: nil).incidents.count == 2)
    }

    @Test func onlyTheLastThirtyDaysCount() {
        let log = IncidentLog([Self.made(.panic, 29), Self.made(.panic, 31), Self.made(.crash, 1, "A"), Self.made(.hang, 1, "A")], start: Self.now - 40.5 * 86_400)
        #expect(log.lines(at: Self.now).map(\.reading) == [.number(1), .number(0), .number(1), .number(1), .number(40)])
        #expect(log.incidents.count == 4)
    }

    /// Without an administrator nothing is known about the whole Mac, and that is not the same as nothing having happened.
    @Test func whatCouldNotBeReadIsNotGood() {
        let lines = IncidentLog([Self.made(.crash, 1, "A")], start: nil, failure: .noPermission).lines(at: Self.now)
        #expect(lines.map(\.reading) == [.unreadable(.noPermission), .unreadable(.noPermission), .number(1), .number(0), .unreadable(.missing)])
        #expect(Rules(purpose: .buying).judge(.incidents, in: lines) == .untested)
    }

    @Test func aDayTellsWhatHappenedToTheMacFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
        let log = IncidentLog([Self.made(.crash, 0, "A"), Self.made(.crash, 0.01, "B"), Self.made(.crash, 0.02, "A"), Self.made(.panic, 0.05), Self.made(.crash, 3, "A")], start: nil)
        let days = log.days(in: calendar)
        #expect(days.map { $0.events.map(\.incidents.count) } == [[1, 2, 1], [1]])
        #expect(days[0].events.map(\.latest.app) == [nil, "A", "B"])
        #expect(log.days(in: calendar, [.panic, .restart]).map(\.events.count) == [1])
    }
}
