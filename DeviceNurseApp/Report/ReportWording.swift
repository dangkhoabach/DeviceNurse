import DeviceNurseCore
import Foundation

extension Bundle {
    var version: String { object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
}

extension Wording {
    /// A check in words. What it holds is what gets written down: mask the record first.
    /// `incidents` are listed one by one when they are asked for: they name the apps somebody uses.
    static func report(_ record: CheckRecord, in language: AppLocale, incidents: IncidentLog? = nil) -> Report {
        AppLocale.speaking(language) { report(record, incidents) }
    }

    private static func report(_ record: CheckRecord, _ incidents: IncidentLog?) -> Report {
        let board = record.board()
        func value(_ id: CheckID) -> String? { board.line(id).flatMap { $0.hasValue ? Wording.value($0) : nil } }
        let system = value(.systemVersion).map { "macOS " + $0.prefix { $0 != " " } }
        let facts = [[value(.chip), value(.memory), value(.driveSize), system], [value(.modelIdentifier), value(.partNumber), value(.serialNumber).map { "\(name(CheckID.serialNumber)) \($0)" }]]
        return Report(
            title: value(.modelName) ?? words("Mac"),
            facts: facts.map { $0.compactMap(\.self).joined(separator: " · ") }.filter { !$0.isEmpty },
            checked: (record.isQuick ? words("Quick Check") + ". " : "") + words("Checked on \(moment(record.date))") + ", " + (board.purpose == .buying ? words("judged for a buyer") : words("judged for the owner")),
            result: headline(board, isReading: false),
            counts: [Verdict.problem, .worthALook, .good, .untested].map { .init(verdict: $0, number: board.count($0), name: name($0)) },
            parts: CheckGroup.allCases.filter { board.groups[$0] != nil }.map { group in
                var part = part(group, board)
                if group == .incidents, let incidents { part.rows += rows(incidents) }
                return part
            },
            labels: .init(attention: words("Not in order"), parts: words("Part by part"), details: words("Everything that was looked at"), open: name(Verdict.untested),
                          check: words("Check"), found: words("Found"), limit: words("What it is held against"), source: words("Source"),
                          page: words("Page \("#") of \("##")"), madeWith: words("Made with DeviceNurse \(record.appVersion), a free and open app"),
                          disclaimer: words("Read by the Mac itself and marked by the person who did the check. This is not a certificate: before you buy, do the check yourself.")))
    }

    private static func part(_ group: CheckGroup, _ board: Board) -> Report.Part {
        let verdict = board.verdict(group)
        // A Mac without a battery needs no table that says so nine times.
        let ids = verdict == .notApplicable ? [] : sections(group).flatMap(\.ids)
        return Report.Part(verdict: verdict, name: name(group), answer: headline(group, board).title, marks: board.marks(group), rows: ids.compactMap(board.line).map { line in
            Report.Row(verdict: board.judgement(line.id)?.verdict, name: name(line.id), value: value(line), note: note(line), limit: yardstick(line.id, board),
                       // Nobody has looked yet, so it comes from nobody.
                       source: line.reading == .unreadable(.notTried) ? "" : name(line.source))
        })
    }

    private static func rows(_ log: IncidentLog) -> [Report.Row] {
        log.days(in: .current).flatMap { day, events in
            events.map { event in
                let times = event.incidents.count
                return Report.Row(verdict: nil, name: sentence(event.latest), value: self.day(day), note: times > 1 ? words("\(times) times") : nil, limit: nil, source: name(Source.machine))
            }
        }
    }

    private static func name(_ source: Source) -> String {
        switch source {
        case .machine: words("The Mac")
        case .person: words("A person")
        case .derived: words("Worked out")
        }
    }

    static func moment(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .shortened, locale: AppLocale.selected.locale))
    }

    static func day(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: AppLocale.selected.locale))
    }
}
