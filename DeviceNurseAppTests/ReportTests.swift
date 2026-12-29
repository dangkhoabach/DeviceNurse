import CoreGraphics
import DeviceNurseCore
import DeviceNurseReaders
import Foundation
import PDFKit
import SystemConfiguration
import Testing
@testable import DeviceNurse

@MainActor
@Suite(.serialized) struct ReportTests {
    private func record(_ kind: String, _ purpose: Purpose = .buying) -> CheckRecord {
        CheckRecord(date: Date(timeIntervalSince1970: 1_767_000_000), appVersion: "1.0", purpose: purpose, lines: CheckGroup.allCases.flatMap { Rehearsal.sample(kind)[$0] ?? [] })
    }

    /// Everything a report is written down as.
    private func texts(_ record: CheckRecord, _ language: AppLocale) throws -> [String] {
        let report = Wording.report(record, in: language), document = try #require(PDFDocument(data: ReportPDF.data(report)))
        return [report.markdown, report.summary, report.fileName(on: record.date), try #require(document.string), document.documentAttributes?.description ?? ""]
    }

    @Test(arguments: AppLocale.allCases)
    func everythingOnA4AndNothingLost(language: AppLocale) throws {
        for kind in ["used", "good", "tried", "desktop"] {
            let report = Wording.report(record(kind).masked(), in: language), document = try #require(PDFDocument(data: ReportPDF.data(report)))
            #expect((3...6).contains(document.pageCount))
            for index in 0..<document.pageCount {
                let size = try #require(document.page(at: index)).bounds(for: .mediaBox).size
                #expect(abs(size.width - 595.276) < 0.01 && abs(size.height - 841.89) < 0.01)
            }
            // Lines that break stand beside those of the next column, and columns can run into each other: word by word, without the gaps.
            func normal(_ text: String) -> String { text.precomposedStringWithCanonicalMapping }
            let text = normal(try #require(document.string)).filter { !$0.isWhitespace }
            var wanted = [report.title, report.result, report.checked, report.labels.disclaimer] + report.facts
            for row in report.parts.flatMap(\.rows) { wanted += [row.name, row.value, row.note, row.limit].compactMap(\.self) }
            let lost = normal(wanted.joined(separator: " ")).split(whereSeparator: \.isWhitespace).filter { !text.contains($0) }
            #expect(lost.isEmpty, "\(lost)")
        }
    }

    @Test func theReportHasALanguageOfItsOwn() {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        Preferences.shared.language = .en
        #expect(Wording.report(record("used"), in: .vi).result == "Có một vấn đề phải xử lý trước khi trả tiền")
        #expect(Wording.report(record("used"), in: .en).result == "One problem to solve before you pay")
        #expect(AppLocale.selected == .en)
    }

    /// The names of apps say something about their user, so they are only in a report that was asked to list them.
    @Test func incidentsAreListedOnlyWhenAskedFor() throws {
        func made(_ kind: Incident.Kind, _ app: String?, _ seconds: Double) -> Incident {
            Incident(kind: kind, date: Date(timeIntervalSince1970: 1_767_000_000 + seconds), app: app, file: URL(filePath: "/reports/\(seconds)"))
        }
        let log = IncidentLog([made(.crash, "Diary", 0), made(.crash, "Diary", 5), made(.panic, nil, 9)], start: nil), short = Wording.report(record("good"), in: .en), long = Wording.report(record("good"), in: .en, incidents: log)
        #expect(!short.markdown.contains("Diary") && !long.summary.contains("Diary"))
        #expect(long.markdown.contains("Diary quit unexpectedly (2 times)") && long.markdown.contains("The whole Mac stopped (kernel panic)"))
        #expect(try #require(PDFDocument(data: ReportPDF.data(long))?.string).contains("Diary"))
        // What counts is the same, however much is listed.
        #expect(long.attention == short.attention && long.counts == short.counts)
    }

    /// An owner reads nothing about a seller, and a Mac without a battery has no table of what it lacks.
    @Test func theReportFitsTheOneWhoAsks() throws {
        let desktop = Wording.report(record("desktop", .owning), in: .en)
        #expect(desktop.parts.first { $0.name == "Battery" }?.rows.isEmpty == true)
        #expect(!desktop.summary.contains("seller"))
        #expect(desktop.checked.hasSuffix("judged for the owner"))
    }

    /// The real thing, on the Mac the test runs on: nothing that belongs to this one Mac or its user gets into a report.
    @Test func nothingPrivateIsWrittenDown() async throws {
        var lines: [Line] = []
        for await (_, found) in Scan.run() { lines += found }
        let record = CheckRecord(date: .now, appVersion: "1.0", purpose: .buying, lines: lines)
        let serial = record.reading(.serialNumber)?.text
        var secrets = [NSUserName(), NSFullUserName(), NSHomeDirectory(), SCDynamicStoreCopyComputerName(nil, nil) as String?, SCDynamicStoreCopyLocalHostName(nil) as String?, serial].compactMap(\.self)
        // Short names such as "runner" can be part of a word.
        secrets = secrets.filter { $0.count > 6 }
        let identifiers = [/[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}/, /(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}/, /\/Users\//]
        for language in AppLocale.allCases {
            for text in try texts(record.masked(), language) {
                for secret in secrets { #expect(!text.localizedCaseInsensitiveContains(secret), "something private is in the report") }
                for identifier in identifiers { #expect(text.firstMatch(of: identifier) == nil) }
            }
        }
        // Asked for, the serial number is there: the search above would have found it.
        if let serial, serial.count > 6 { #expect(try texts(record, .en)[0].contains(serial)) }
    }

    @Test func aReportIsQuick() throws {
        let record = record("used").masked()
        _ = ReportPDF.data(Wording.report(record, in: .vi))
        let clock = ContinuousClock()
        let words = clock.measure { _ = Wording.report(record, in: .vi) }, report = Wording.report(record, in: .vi)
        let pdf = clock.measure { _ = ReportPDF.data(report) }, markdown = clock.measure { _ = report.markdown + report.summary }
        if let folder = ProcessInfo.processInfo.environment["REPORTS"] {
            for kind in ["used", "tried", "desktop"] {
                for language in AppLocale.allCases { try ReportPDF.data(Wording.report(self.record(kind).masked(), in: language)).write(to: URL(filePath: "\(folder)/\(kind)-\(language).pdf")) }
            }
            try Wording.report(record, in: .vi).markdown.write(toFile: folder + "/used.md", atomically: true, encoding: .utf8)
            try Wording.report(record, in: .vi).summary.write(toFile: folder + "/used.txt", atomically: true, encoding: .utf8)
        }
        print("words \(words), PDF \(pdf), Markdown \(markdown)")
        // Three times what is asked for, as the Macs that build in the cloud are slow.
        #expect(words + pdf < .milliseconds(900) && markdown < .milliseconds(60))
    }

    @Test func theHistoryKeepsOneCheckOfADay() async throws {
        let store = CheckStore(folder: FileManager.default.temporaryDirectory.appending(path: "history-\(UUID().uuidString)"))
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let noon = try #require(Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now))
        func check(_ hours: Double, _ capacity: Double) -> CheckRecord { CheckRecord(date: noon + hours * 3_600, appVersion: "1.0", purpose: .owning, lines: [Line(.batteryCapacity, .number(capacity))]) }
        try store.save(check(-1, 97))
        let history = History(store)
        history.keep(check(0, 96)); history.keep(check(1, 95))
        await history.load()
        // The one of an earlier run stays; of this run only the last.
        #expect(history.records == [check(1, 95), check(-1, 97)] && store.load() == history.records)
        history.keep(check(25, 94))
        #expect(history.records.count == 3 && store.load().count == 3)

        let nowhere = History(nil)
        nowhere.keep(check(0, 96))
        #expect(nowhere.records.isEmpty && !nowhere.keepsChecks)
    }
}
