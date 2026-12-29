import Foundation

/// What a whole report says, read only when somebody wants to know.
public struct IncidentDetails: Sendable, Equatable {
    /// What can be said about the reason. It never names a broken part: a report shows where the
    /// Mac noticed the fault, which is not always where the fault is.
    public enum Cause: Sendable, Equatable {
        /// A part of the Mac itself reported an error.
        case hardware
        /// macOS no longer answered, and the Mac started again to get out of it.
        case stoppedAnswering
        /// Software of somebody else was at work in the core of macOS.
        case kernelExtension(String)
        case unknown
        /// The app, not the Mac.
        case app
    }

    public let cause: Cause
    /// The part of the report worth reading, in the words of macOS.
    public let excerpt: String

    /// What a panic says of itself, from the source code of the macOS kernel and from real reports.
    /// The first that fits counts.
    private static let signs: [(sign: String, cause: Cause)] = [
        ("PlatformErrorHandler", .hardware),
        ("Machine Check", .hardware),
        ("watchdog timeout", .stoppedAnswering),
    ]

    public init?(_ kind: Incident.Kind, _ data: Data) {
        let end = data.firstIndex(of: UInt8(ascii: "\n")) ?? data.endIndex
        switch kind {
        case .panic:
            // A panic of macOS on a Mac with a T2 chip is written down by that chip, under another name.
            let text = Self.string("macOSPanicString", in: data) ?? Self.string("panicString", in: data) ?? Self.string("panic_string", in: data) ?? String(decoding: data, as: UTF8.self)
            guard let start = text.range(of: "panic(")?.lowerBound else { return nil }
            let panic = text[start...], first = panic.prefix { !$0.isNewline }
            let extensions = Self.extensions(in: panic)
            cause = Self.signs.first { first.contains($0.sign) }?.cause ?? extensions.first.map(Cause.kernelExtension) ?? .unknown
            excerpt = ([String(first)] + extensions).joined(separator: "\n")
        case .restart:
            let text = String(decoding: data[end...], as: UTF8.self), faults = text.split(whereSeparator: \.isNewline).first { $0.hasPrefix("Boot faults:") }
            cause = faults?.contains("wdog") == true ? .stoppedAnswering : .unknown
            excerpt = faults.map(String.init) ?? text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .crash:
            guard let body = (try? JSONSerialization.jsonObject(with: data[end...])) as? [String: Any] else { return nil }
            let exception = body["exception"] as? [String: Any], termination = body["termination"] as? [String: Any], app = body["bundleInfo"] as? [String: Any]
            let notes = (body["asi"] as? [String: [String]])?.values.flatMap(\.self) ?? []
            cause = .app
            excerpt = [[body["procName"] as? String, app?["CFBundleShortVersionString"] as? String].compactMap(\.self).joined(separator: " "),
                       [exception?["type"], exception?["signal"], exception?["subtype"]].compactMap { $0 as? String }.joined(separator: ", "),
                       termination?["indicator"] as? String ?? "", notes.joined(separator: "\n")].filter { !$0.isEmpty }.joined(separator: "\n")
        case .hang:
            let fields = ["Command:", "Version:", "Event:", "Duration:"]
            cause = .app
            excerpt = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).filter { line in fields.contains { line.hasPrefix($0) } }.joined(separator: "\n")
        }
    }

    /// The text under a key, without reading the megabytes about every process that come after it.
    private static func string(_ key: String, in data: Data) -> String? {
        guard let name = data.range(of: Data("\"\(key)\"".utf8)), let start = data[name.upperBound...].firstIndex(of: UInt8(ascii: "\"")) else { return nil }
        var end = start + 1
        while end < data.endIndex, data[end] != UInt8(ascii: "\"") { end += data[end] == UInt8(ascii: "\\") ? 2 : 1 }
        guard end < data.endIndex else { return nil }
        return try? JSONDecoder().decode(String.self, from: data[start...end])
    }

    /// Software in the core of macOS that is not from Apple, as listed under a panic:
    /// "   com.example.driver(1.2)[…]@0x…->0x…".
    private static func extensions(in panic: Substring) -> [String] {
        guard let list = panic.range(of: "Kernel Extensions in backtrace:") else { return [] }
        return panic[list.upperBound...].split(separator: "\n").prefix { $0.first?.isWhitespace == true }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("com.apple.") && !$0.hasPrefix("dependency:") }
            .compactMap { $0.split(separator: "(").first.map(String.init) }
    }
}
