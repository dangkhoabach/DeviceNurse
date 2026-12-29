import Foundation

/// Something that went wrong on this Mac, as macOS wrote it down.
public struct Incident: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable {
        /// The core of macOS stopped, and with it everything else.
        case panic
        /// The Mac started again without having been shut down, and without a panic to explain it.
        case restart
        case crash, hang
    }

    public let kind: Kind
    public let date: Date
    /// The app it happened to. `nil` when it was the whole Mac.
    public let app: String?
    public let file: URL
    public var id: URL { file }

    public init(kind: Kind, date: Date, app: String?, file: URL) {
        self.kind = kind
        self.date = date
        self.app = app
        self.file = file
    }

    /// How much of a file is enough to know what it is about. A panic takes three megabytes.
    public static let headLength = 4_096

    /// Beside its reports macOS keeps a small note about the last panic. The note stays when the
    /// report itself was thrown away, by macOS, by an app that cleans up, or by somebody who wants to sell the Mac.
    public static let panicNote = ".contents.panic"

    /// The name of the report that note was written for.
    public static func panicFile(named note: String) -> String? {
        note.firstMatch(of: /"log_path" *: *"[^"]*?([^"\/]+\.panic)"/).map { String($0.output.1) }
    }

    /// `nil` for the many reports that are no incident: heavy use of the processor, the drive or
    /// the memory, and the statistics macOS gathers for Apple.
    public init?(head: Data, file: URL) {
        let text = String(decoding: head, as: UTF8.self), name = file.lastPathComponent, type = file.pathExtension
        if name == Self.panicNote {
            guard let date = Self.panicFile(named: text).flatMap(Self.date(inName:)) else { return nil }
            self.init(kind: .panic, date: date, app: nil, file: file)
            return
        }
        guard !name.hasPrefix(".") else { return nil }
        let first = text.prefix { !$0.isNewline }
        let header = (try? JSONSerialization.jsonObject(with: Data(first.utf8))) as? [String: Any] ?? [:]
        func value(_ field: String) -> String? {
            text.split(whereSeparator: \.isNewline).first { $0.hasPrefix(field + ":") }?.dropFirst(field.count + 1).trimmingCharacters(in: .whitespaces)
        }

        let kind: Kind, app: String?
        switch header["bug_type"] as? String {
        case "210": (kind, app) = (.panic, nil)
        case "115": (kind, app) = (.restart, nil)
        // macOS also writes one about a process that did something wrong and went on running.
        case "309" where (header["is_simulated"] as? Int ?? 0) == 0: (kind, app) = (.crash, header["app_name"] as? String ?? header["name"] as? String)
        case nil where type == "panic": (kind, app) = (.panic, nil)
        case nil where type == "hang": (kind, app) = (.hang, value("Command"))
        default: return nil
        }
        guard let date = (header["timestamp"] as? String ?? value("Date/Time")).flatMap(Self.date(_:)) ?? Self.date(inName: name) else { return nil }
        self.init(kind: kind, date: date, app: app, file: file)
    }

    /// "2026-12-26 22:20:22.38 +0700"
    static func date(_ text: String) -> Date? {
        var time = tm()
        guard text.count >= 25, strptime(text.prefix(19) + " " + text.suffix(5), "%Y-%m-%d %H:%M:%S %z", &time) != nil else { return nil }
        let offset = time.tm_gmtoff
        return Date(timeIntervalSince1970: Double(timegm(&time) - offset))
    }

    /// The moment in a name such as "Kernel_2026-12-26-222022_MacBook.panic", in the time of this Mac.
    public static func date(inName name: String) -> Date? {
        var time = tm()
        guard let stamp = name.firstMatch(of: /20\d\d-\d\d-\d\d-\d{6}/), strptime(String(stamp.output), "%Y-%m-%d-%H%M%S", &time) != nil else { return nil }
        time.tm_isdst = -1
        return Date(timeIntervalSince1970: Double(mktime(&time)))
    }
}

/// Everything macOS still has reports about. It throws old ones away by itself, so an empty log
/// only speaks for the days it reaches back.
public struct IncidentLog: Sendable, Equatable {
    /// The newest first.
    public let incidents: [Incident]
    /// When the oldest report of any kind was written.
    public let start: Date?
    /// Why the reports about the whole Mac could not be read: only an administrator may.
    public let failure: ReadFailure?

    public init(_ found: [Incident], start: Date?, failure: ReadFailure? = nil) {
        // The Mac also notes the restart that follows a panic. That is one incident, not two. But a panic explains
        // no more than the one restart next to it: after another one, the report of that panic may be gone.
        let restarts = found.filter { $0.kind == .restart }
        var pairs = found.filter { $0.kind == .panic }.flatMap { panic in restarts.map { (panic: panic.id, restart: $0.id, gap: abs($0.date.timeIntervalSince(panic.date))) } }
            .filter { $0.gap < 300 }.sorted { $0.gap < $1.gap }
        var echoes: Set<URL> = []
        while let next = pairs.first {
            echoes.insert(next.restart)
            pairs.removeAll { $0.panic == next.panic || $0.restart == next.restart }
        }
        incidents = found.filter { !echoes.contains($0.id) }.sorted { $0.date > $1.date }
        self.start = start
        self.failure = failure
    }

    /// What of it belongs into a check.
    public func lines(at now: Date) -> [Line] {
        let first = now - Threshold.incidentDays.value * 86_400
        func count(_ kind: Incident.Kind) -> Reading { .number(incidents.count { $0.kind == kind && $0.date >= first }) }
        return [
            Line(.panics, failure.map(Reading.unreadable) ?? count(.panic)),
            Line(.restarts, failure.map(Reading.unreadable) ?? count(.restart)),
            Line(.crashes, count(.crash)),
            Line(.hangs, count(.hang)),
            Line(.incidentReach, Reading(start.map { max(0, (now.timeIntervalSince($0) / 86_400).rounded(.down)) })),
        ]
    }

    /// The same thing happening again and again on one day.
    public struct Event: Sendable, Equatable, Identifiable {
        /// The newest first, and never empty.
        public let incidents: [Incident]
        public var latest: Incident { incidents[0] }
        public var id: URL { latest.id }
    }

    /// Day by day, the newest first; on each day what happened to the whole Mac before what happened to an app.
    public func days(in calendar: Calendar, _ kinds: Set<Incident.Kind> = Set(Incident.Kind.allCases)) -> [(day: Date, events: [Event])] {
        Dictionary(grouping: incidents.filter { kinds.contains($0.kind) }) { calendar.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }
            .map { day, incidents in
                let events = Dictionary(grouping: incidents) { [$0.kind.rawValue, $0.app ?? ""] }.values.map(Event.init)
                return (day, events.sorted { ($0.latest.app == nil ? 0 : 1, $1.latest.date) < ($1.latest.app == nil ? 0 : 1, $0.latest.date) })
            }
    }
}
