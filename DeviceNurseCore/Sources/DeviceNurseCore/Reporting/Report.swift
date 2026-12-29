import Foundation

/// A check put into words, ready to be written down. Whoever fills it in chooses the language;
/// the PDF, the Markdown and the summary only differ in how they look.
public struct Report: Sendable, Equatable {
    public struct Row: Sendable, Equatable {
        public var verdict: Verdict?
        public var name, value: String
        public var note: String?
        /// What the value was held against.
        public var limit: String?
        public var source: String

        public init(verdict: Verdict?, name: String, value: String, note: String?, limit: String?, source: String) {
            self.verdict = verdict
            self.name = name
            self.value = value
            self.note = note
            self.limit = limit
            self.source = source
        }
    }

    public struct Part: Sendable, Equatable {
        public var verdict: Verdict?
        public var name, answer: String
        public var marks: [Verdict]
        public var rows: [Row]

        public init(verdict: Verdict?, name: String, answer: String, marks: [Verdict], rows: [Row]) {
            self.verdict = verdict
            self.name = name
            self.answer = answer
            self.marks = marks
            self.rows = rows
        }
    }

    public struct Count: Sendable, Equatable {
        public var verdict: Verdict
        public var number: Int
        public var name: String

        public init(verdict: Verdict, number: Int, name: String) {
            self.verdict = verdict
            self.number = number
            self.name = name
        }
    }

    /// The words of the report itself.
    public struct Labels: Sendable, Equatable {
        public var attention, parts, details, notTested: String
        public var check, found, limit, source: String
        /// "Page # of ##".
        public var page: String
        public var madeWith, disclaimer: String

        public init(attention: String, parts: String, details: String, notTested: String, check: String, found: String, limit: String, source: String,
                    page: String, madeWith: String, disclaimer: String) {
            self.attention = attention
            self.parts = parts
            self.details = details
            self.notTested = notTested
            self.check = check
            self.found = found
            self.limit = limit
            self.source = source
            self.page = page
            self.madeWith = madeWith
            self.disclaimer = disclaimer
        }
    }

    public var title: String
    /// What this Mac is, a line each.
    public var facts: [String]
    public var checked, result: String
    public var counts: [Count]
    public var parts: [Part]
    public var labels: Labels

    public init(title: String, facts: [String], checked: String, result: String, counts: [Count], parts: [Part], labels: Labels) {
        self.title = title
        self.facts = facts
        self.checked = checked
        self.result = result
        self.counts = counts
        self.parts = parts
        self.labels = labels
    }

    /// Everything that is not in order, the worst first.
    public var attention: [Row] {
        [Verdict.problem, .worthALook].flatMap { verdict in parts.flatMap(\.rows).filter { $0.verdict == verdict } }
    }

    /// A name for a file, without the signs a file name can't have.
    public func fileName(on date: Date) -> String {
        let day = date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        return "DeviceNurse \(title) \(day)".replacing(/[\/:\\]/, with: "-")
    }
}

extension Verdict {
    /// The verdict as one sign, for places without colour.
    public var sign: String {
        switch self {
        case .good: "✓"
        case .worthALook: "!"
        case .problem: "✕"
        case .untested: "?"
        case .notApplicable: "–"
        }
    }
}

extension Report {
    private func line(of row: Row) -> String { "\(row.name): \(row.value)" }
    private var countLine: String { counts.map { "\($0.verdict.sign) \($0.number) \($0.name)" }.joined(separator: " · ") }

    public var markdown: String {
        func cell(_ text: String) -> String { text.replacing("|", with: "\\|").replacing("\n", with: " ") }
        var text = "# \(title)\n\n" + (facts + [checked]).joined(separator: "  \n") + "\n\n**\(result)**\n\n\(countLine)\n"
        if !attention.isEmpty {
            text += "\n## \(labels.attention)\n\n"
            for row in attention { text += "- \(row.verdict?.sign ?? "") **\(line(of: row))**" + (row.limit.map { "  \n  \($0)" } ?? "") + "\n" }
        }
        for part in parts {
            text += "\n## " + [part.verdict?.sign, "\(part.name): \(part.answer)"].compactMap(\.self).joined(separator: " ") + "\n"
            guard !part.rows.isEmpty else { continue }
            text += "\n|  | \(cell(labels.check)) | \(cell(labels.found)) | \(cell(labels.limit)) | \(cell(labels.source)) |\n|---|---|---|---|---|\n"
            for row in part.rows {
                let name = row.name + (row.note.map { " (\($0))" } ?? "")
                text += "| \(row.verdict?.sign ?? "") | \(cell(name)) | \(cell(row.value)) | \(cell(row.limit ?? "")) | \(cell(row.source)) |\n"
            }
        }
        return text + "\n---\n\n\(labels.disclaimer)  \n\(labels.madeWith)\n"
    }

    /// Short enough for a message.
    public var summary: String {
        var lines = [title] + facts + [checked, "", result]
        lines += attention.map { "\($0.verdict?.sign ?? "") \(line(of: $0))" }
        let good = parts.filter { $0.verdict == .good }.map(\.name), open = parts.filter { $0.verdict == .untested }.map(\.name)
        if !good.isEmpty { lines.append("✓ " + good.joined(separator: ", ")) }
        if !open.isEmpty { lines.append("? \(labels.notTested): " + open.joined(separator: ", ")) }
        return (lines + ["", labels.disclaimer, labels.madeWith]).joined(separator: "\n")
    }
}
