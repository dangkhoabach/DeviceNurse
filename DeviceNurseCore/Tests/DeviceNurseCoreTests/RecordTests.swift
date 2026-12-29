@testable import DeviceNurseCore
import Foundation
import Testing

struct RecordTests {
    static let start = Date(timeIntervalSince1970: 1_767_000_000)

    static func record(_ lines: [Line], days: Double = 0) -> CheckRecord {
        CheckRecord(date: start + days * 86_400, appVersion: "1.0", purpose: .owning, lines: lines)
    }

    /// In a folder of its own that is gone afterwards.
    private func withStore(_ body: (CheckStore) throws -> Void) throws {
        let store = CheckStore(folder: FileManager.default.temporaryDirectory.appending(path: "check-\(UUID().uuidString)"))
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try body(store)
    }

    @Test func onlyTheEndOfTheSerialNumberStays() {
        let record = Self.record([Line(.serialNumber, .text("C02EXAMPLE123")), Line(.chip, .text("Apple M3 Pro"))])
        #expect(!record.isMasked && record.masked().isMasked)
        #expect(record.masked().reading(.serialNumber) == .text("•••••••••E123"))
        #expect(record.masked().masked() == record.masked())
        #expect(record.masked().reading(.chip) == .text("Apple M3 Pro"))
        #expect(CheckRecord.mask("1234") == "••••" && CheckRecord.mask("") == "••••")
    }

    @Test func aCheckComesBackAsItWasKept() throws {
        try withStore { store in
            #expect(store.load().isEmpty)
            let lines = [Line(.batteryCapacity, .number(96.4)), Line(.fileVault, .unreadable(.timedOut)), Line(.keys, .flag(true), source: .person), Line(.fans, .notApplicable),
                         Line(.serialNumber, .text("C02EXAMPLE123"))]
            let old = Self.record(lines), new = Self.record([Line(.batteryCapacity, .number(95))], days: 3)
            try store.save(old); try store.save(new)
            #expect(store.load() == [new, old.masked()])
            #expect(try !String(contentsOf: store.file(of: old.date), encoding: .utf8).contains("EXAMPLE"))
            // Kept again, it takes the place of itself.
            try store.save(old)
            #expect(store.load().count == 2)
        }
    }

    /// A file from another version, a torn one and one that is none of ours.
    @Test func whatCantBeReadIsLeftOut() throws {
        try withStore { store in
            try store.save(Self.record([Line(.batteryCapacity, .number(96))]))
            let file = store.file(of: Self.start), text = try String(contentsOf: file, encoding: .utf8)
            func write(_ text: String, _ name: String) throws { try Data(text.utf8).write(to: store.folder.appending(path: name)) }
            try write(text.replacing("battery.capacity", with: "battery.somethingNew"), "unknown-line.json")
            try write(text.replacing("\"format\":1", with: "\"format\":2"), "newer.json")
            try write(String(text.dropLast(20)), "torn.json")
            try write("hello", "note.txt")
            #expect(store.load().map(\.lines.count).sorted() == [0, 1])
            #expect(try FileManager.default.contentsOfDirectory(atPath: store.folder.path).count == 5)
        }
    }

    @Test func aComparisonShowsWhatChangedAndNothingElse() {
        let old = Self.record([
            Line(.batteryCapacity, .number(81)), Line(.batteryCycles, .number(400)), Line(.batteryDesignCycles, .number(1_000)), Line(.batteryCharge, .number(20)),
            Line(.driveWear, .number(3)), Line(.driveSMART, .flag(true)), Line(.keys, .flag(true), source: .person), Line(.speakers, .unreadable(.notTried)), Line(.touchID, .unreadable(.notTried)),
        ])
        let new = Self.record([
            Line(.batteryCapacity, .number(79)), Line(.batteryCycles, .number(431)), Line(.batteryDesignCycles, .number(1_000)), Line(.batteryCharge, .number(90)),
            Line(.driveWear, .number(3)), Line(.driveSMART, .flag(false)), Line(.keys, .unreadable(.notTried)), Line(.speakers, .flag(true), source: .person), Line(.touchID, .unreadable(.skipped)),
        ], days: 90)
        let comparison = Comparison(from: old, to: new, purpose: .owning)
        #expect(comparison.changes.map(\.id) == [.batteryCapacity, .driveSMART, .batteryCycles])
        #expect(comparison.changes.map(\.isWorse) == [true, true, false])
        #expect(comparison.changes[0].verdictBefore == .good && comparison.changes[0].verdictAfter == .worthALook)
        #expect(comparison.onlyOnce == [.keys, .speakers])
        #expect(comparison.isSameMac)
        #expect(Comparison(from: old, to: old, purpose: .buying).changes.isEmpty)
    }

    /// A kept check has a masked number, the one on the screen a whole one: still the same Mac.
    @Test func anotherMacIsNoticed() {
        func mac(_ serial: String, _ model: String) -> CheckRecord { Self.record([Line(.serialNumber, .text(serial)), Line(.modelIdentifier, .text(model))]) }
        let first = mac("C02EXAMPLE123", "Mac15,6")
        #expect(Comparison(from: first.masked(), to: first, purpose: .owning).isSameMac)
        #expect(!Comparison(from: first, to: mac("C02EXAMPLE999", "Mac15,6"), purpose: .owning).isSameMac)
        #expect(!Comparison(from: first, to: mac("C02EXAMPLE123", "Mac16,1"), purpose: .owning).isSameMac)
    }
}

struct ReportTests {
    static let report = Report(
        title: "Mac | A/B", facts: ["Apple M3 Pro · 36 GB"], checked: "Checked today", result: "One problem",
        counts: [.init(verdict: .problem, number: 1, name: "Problem"), .init(verdict: .good, number: 2, name: "Good")],
        parts: [
            .init(verdict: .worthALook, name: "Battery", answer: "Worn", marks: [.worthALook], rows: [.init(verdict: .worthALook, name: "Holds", value: "78%", note: nil, limit: "80%", source: "Mac")]),
            .init(verdict: .problem, name: "Drive", answer: "Fails | soon", marks: [.problem], rows: [.init(verdict: .problem, name: "Self|test", value: "Failing", note: "Read\ntwice", limit: nil, source: "Mac")]),
            .init(verdict: .good, name: "Sensors", answer: "Fine", marks: [.good], rows: []),
            .init(verdict: .untested, name: "Screen", answer: "Nobody tried", marks: [.untested], rows: []),
        ],
        labels: .init(attention: "Not in order", parts: "Parts", details: "Details", notTested: "Not tested", check: "Check", found: "Found", limit: "Held against", source: "Source",
                      page: "Page # of ##", madeWith: "DeviceNurse 1.0", disclaimer: "Not a certificate."))

    @Test func theWorstComesFirst() { #expect(Self.report.attention.map(\.name) == ["Self|test", "Holds"]) }

    /// Every row of a table has as many cells as its head, whatever is written in them.
    @Test func tablesStayWhole() {
        let rows = Self.report.markdown.split(separator: "\n").filter { $0.hasPrefix("|") }
        #expect(rows.count == 6)
        for row in rows { #expect(row.replacing("\\|", with: "").count { $0 == "|" } == 6, "\(row)") }
        #expect(Self.report.markdown.contains("| ✕ | Self\\|test (Read twice) | Failing |  | Mac |"))
    }

    @Test func theSummaryFitsAMessage() {
        #expect(Self.report.summary == """
        Mac | A/B
        Apple M3 Pro · 36 GB
        Checked today

        One problem
        ✕ Self|test: Failing
        ! Holds: 78%
        ✓ Sensors
        ? Not tested: Screen

        Not a certificate.
        DeviceNurse 1.0
        """)
    }

    @Test func theFileNameIsOne() { #expect(Self.report.fileName(on: RecordTests.start) == "DeviceNurse Mac | A-B 2025-12-29") }
}
