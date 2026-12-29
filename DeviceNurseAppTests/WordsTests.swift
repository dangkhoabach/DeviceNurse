import DeviceNurseCore
import Foundation
import Testing
@testable import DeviceNurse

/// The words are the point of the app: none may be missing, and none may say more than was read.
@MainActor
@Suite(.serialized) struct WordsTests {
    private struct Table: Decodable {
        struct Entry: Decodable {
            struct Localization: Decodable {
                struct Unit: Decodable { var value: String }
                var stringUnit: Unit?
            }
            var localizations: [String: Localization]?
        }
        var strings: [String: Entry]
    }

    private static func gaps(_ text: String) -> [String] {
        text.matches(of: /%(?:\d+\$)?(lld|@)/).map { String($0.output.1) }.sorted()
    }

    /// Runs `body` in one language after the other.
    private func inBothLanguages(_ body: (AppLocale) -> Void) {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        for language in AppLocale.allCases {
            Preferences.shared.language = language
            body(language)
        }
    }

    private func board(_ kind: String, _ purpose: Purpose, _ changes: [CheckID: Reading] = [:]) -> Board {
        Board(Rehearsal.sample(kind).mapValues { $0.map { line in changes[line.id].map { Line(line.id, $0) } ?? line } }, purpose: purpose)
    }

    /// Every text has its Vietnamese one, with the same gaps to fill.
    @Test func everythingIsTranslated() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../DeviceNurseApp/Resources/Localizable.xcstrings")
        let table = try JSONDecoder().decode(Table.self, from: Data(contentsOf: file))
        #expect(table.strings.count > 300)
        for (key, entry) in table.strings {
            let text = entry.localizations?["vi"]?.stringUnit?.value ?? ""
            #expect(!text.isEmpty, "\(key)")
            #expect(Self.gaps(text) == Self.gaps(key), "\(key)")
        }
    }

    @Test func everyLineIsExplained() {
        inBothLanguages { language in
            let board = board("used", .buying)
            for id in CheckID.allCases {
                #expect(!Wording.name(id).isEmpty && !Wording.meaning(id).isEmpty && id.origin != "", "\(id)")
                if id.isHandsOn { #expect(!Wording.task(id).title.isEmpty && Wording.task(id).title != Wording.name(id) && Wording.seconds(id) > 0, "\(id)") }
                #expect((Wording.yardstick(id, board) != nil) == Rules.isJudged(id), "\(id)")
                for reason in ReadFailure.allCases { #expect(Wording.note(Line(id, .unreadable(reason))) != nil) }
            }
            #expect(Set(CheckID.allCases.map { "\($0.group) \(Wording.name($0))" }).count == CheckID.allCases.count, "two lines of a group share a name in \(language)")
        }
    }

    /// Every line has its place on the page of its group, and only one.
    @Test func everyLineIsOnAPage() {
        #expect(CheckGroup.allCases.flatMap { Wording.sections($0).flatMap(\.ids) }.sorted { $0.rawValue < $1.rawValue } == CheckID.allCases.sorted { $0.rawValue < $1.rawValue })
    }

    @Test func valuesAreReadableInBothLanguages() {
        let values: [(CheckID, Value, String, String)] = [
            (.batteryCapacity, .number(79.96), "79.9%", "79,9%"), (.batteryCapacity, .number(80), "80%", "80%"), (.batteryCycles, .number(1_012), "1,012", "1.012"),
            (.memory, .number(38_654_705_664), "36 GB", "36 GB"), (.driveWritten, .number(48_300_000_000_000), "48.3 TB", "48,3 TB"), (.wifiSignal, .number(-57), "−57 dBm", "−57 dBm"),
            (.wifiStandard, .text("802.11ax"), "Wi-Fi 6 (802.11ax)", "Wi-Fi 6 (802.11ax)"), (.wifiStandard, .text("802.11xy"), "802.11xy", "802.11xy"),
            (.drivePowerOnHours, .number(1), "1 hour", "1 giờ"), (.drivePowerOnHours, .number(1_840), "1,840 hours", "1.840 giờ"), (.newestSystem, .number(27), "macOS 27", "macOS 27"),
            (.managedProfiles, .number(0), "None", "Không có"), (.activationLock, .flag(true), "On", "Bật"), (.automatedEnrollment, .flag(false), "No sign", "Chưa thấy"),
            (.driveWarnings, .text("none"), "None", "Không có"), (.fanSpeed, .number(0), "Standing still", "Đứng yên"), (.hottestSensor, .number(43.2), "43 °C", "43 °C"),
            (.panics, .number(0), "None in 30 days", "Không có trong 30 ngày"), (.panics, .number(2), "2 in 30 days", "2 lần trong 30 ngày"),
            (.incidentReach, .number(0), "Less than a day", "Chưa tới một ngày"), (.incidentReach, .number(1), "1 day", "1 ngày"),
        ]
        inBothLanguages { language in
            for (id, value, english, vietnamese) in values {
                #expect(Wording.value(Line(id, .value(value))) == (language == .en ? english : vietnamese))
            }
        }
    }

    /// What was tried and gave nothing is another thing than what nobody has tried.
    @Test func whatCouldNotBeReadIsNotCalledUntested() {
        let untried: Set<ReadFailure> = [.notTried, .skipped, .notAllowed, .notSetUp]
        inBothLanguages { language in
            for reason in ReadFailure.allCases {
                let value = Wording.value(Line(.fileVault, .unreadable(reason)))
                #expect((value == (language == .en ? "Not tested" : "Chưa thử")) == untried.contains(reason), "\(reason)")
            }
            #expect(Wording.value(Line(.bluetooth, .unreadable(.switchedOff))) == (language == .en ? "Not readable" : "Không đọc được"))
        }
        let changes: [CheckID: Reading] = [.fileVault: .unreadable(.timedOut), .bluetooth: .unreadable(.switchedOff), .panics: .unreadable(.noPermission)]
        let lines = CheckGroup.allCases.flatMap { Rehearsal.sample("good")[$0] ?? [] }.map { line in changes[line.id].map { Line(line.id, $0) } ?? line }
        let report = Wording.report(CheckRecord(date: .now, appVersion: "1.0", purpose: .buying, lines: lines), in: .en), rows = report.parts.flatMap(\.rows)
        for id in changes.keys { #expect(rows.contains { $0.name == name(id) && $0.value == "Not readable" }) }
        // The number and the short list hold both kinds, so they are called neither.
        #expect(report.counts.last?.name == "Unknown" && report.summary.contains("? Unknown: ") && !report.summary.contains("Not tested"))
    }

    private func name(_ id: CheckID) -> String { AppLocale.speaking(.en) { Wording.name(id) } }

    /// Apple can have a Mac on record that shows no sign of it.
    @Test func noSignOfAnEnrollmentIsNotGood() {
        let board = board("good", .buying)
        #expect(board.judgement(.automatedEnrollment)?.verdict == nil && board.reading(.automatedEnrollment) == .flag(false))
        #expect(board.marks(.locks).count == board.groups[.locks]!.count { Rules.isJudged($0.id) && board.judgement($0.id)?.verdict != nil })
    }

    /// A short history must not look like a clean one, and an unread one not like an empty one.
    @Test func aQuietHistorySaysHowFarItReaches() {
        inBothLanguages { language in
            @MainActor func headline(_ changes: [CheckID: Reading]) -> Headline { Wording.incidents(board("good", .buying, changes)) }
            let long = headline([:]), short = headline([.incidentReach: .number(6)]), unread = headline([.panics: .unreadable(.noPermission), .restarts: .unreadable(.noPermission)])
            #expect(short.title != long.title && short.advice.contains(language == .en ? "6 days" : "6 ngày"))
            #expect(unread.title == (language == .en ? "The history could not be read" : "Không đọc được lịch sử"))
            // A panic weighs more than a history that could not be read to its end.
            #expect(headline([.panics: .number(1), .restarts: .number(4)]).title == (language == .en ? "The whole Mac stopped not long ago" : "Cả máy vừa bị sập gần đây"))
        }
    }

    @Test func theHeadlineCountsWhatIsWrong() {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        Preferences.shared.language = .en
        #expect(Wording.headline(board("used", .buying), isReading: false) == "One problem to solve before you pay")
        #expect(Wording.headline(board("used", .buying, [.driveSMART: .flag(false)]), isReading: false) == "2 problems to solve before you pay")
        #expect(Wording.headline(board("used", .owning), isReading: false) == "No problem found, 3 things are worth a look")
        #expect(Wording.headline(board("good", .buying), isReading: false) == "Everything that was read is good")
        #expect(Wording.headline(board("good", .buying, [.virtualMachine: .flag(true)]), isReading: false) == "This is not a real Mac")
        // A buyer has to know first that the lock was not read, whatever else there is. A real problem still comes before it.
        let unread = [CheckID.activationLock: Reading.unreadable(.missing)], unknown = "Still unknown: whether this Mac is locked, or belongs to somebody else"
        #expect(Wording.headline(board("good", .buying, unread), isReading: false) == unknown)
        #expect(Wording.headline(board("good", .buying, unread.merging([.findMy: .flag(true)]) { $1 }), isReading: false) == unknown)
        #expect(Wording.headline(board("good", .buying, [.mdmEnrollment: .unreadable(.missing)]), isReading: false) == unknown)
        #expect(Wording.headline(board("good", .buying, unread.merging([.driveSMART: .flag(false)]) { $1 }), isReading: false) == "One problem to solve before you pay")
        #expect(Wording.headline(board("good", .buying, [.activationLock: .notApplicable]), isReading: false) == "Everything that was read is good")
        #expect(Wording.headline(board("good", .owning, unread), isReading: false) == "Everything that was read is good")
        // While it still reads, only a problem with the locks is worth saying.
        #expect(Wording.headline(board("good", .buying), isReading: true) == "Reading this Mac…")
        #expect(Wording.headline(board("used", .buying), isReading: true) == "One problem to solve before you pay")
    }

    /// Bad news about the locks is never softened, and an owner is not told what to ask a seller.
    @Test func theLocksSpeakToTheOneWhoAsks() {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        Preferences.shared.language = .en
        func title(_ purpose: Purpose, _ changes: [CheckID: Reading] = [:]) -> String { Wording.headline(.locks, board("good", purpose, changes)).title }
        #expect(title(.buying) == "No lock was found")
        #expect(title(.buying, [.activationLock: .flag(true)]) == "This Mac is still locked to someone")
        #expect(title(.buying, [.automatedEnrollment: .flag(true)]) == "This Mac belongs to an organization")
        #expect(title(.buying, [.blockedAppleServers: .number(1)]) == "This Mac is kept from asking who it belongs to")
        #expect(title(.buying, [.activationLock: .unreadable(.missing)]) == "Not all of the locks could be read")
        #expect(title(.buying, [.activationLock: .unreadable(.missing), .findMy: .flag(true)]) == "Not all of the locks could be read")
        #expect(title(.owning, [.activationLock: .flag(true)]) == "Protected, and managed by nobody else")
        #expect(title(.owning, [.mdmEnrollment: .flag(true)]) == "An organization manages this Mac")

        for kind in ["used", "good", "desktop"] {
            for changes: [CheckID: Reading] in [[:], [.activationLock: .flag(true)], [.mdmEnrollment: .flag(true)], [.blockedAppleServers: .number(1)], [.otherProfiles: .number(1)], [.activationLock: .unreadable(.missing)]] {
                let board = board(kind, .owning, changes)
                for group in CheckGroup.allCases {
                    let headline = Wording.headline(group, board)
                    #expect(!headline.title.isEmpty && !headline.advice.isEmpty)
                    #expect(!headline.advice.contains("seller") && !headline.advice.contains("pay"), "\(headline.advice)")
                }
            }
        }
    }
}
