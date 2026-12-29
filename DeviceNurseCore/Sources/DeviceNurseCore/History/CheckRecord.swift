import Foundation

/// One check as it is kept and as every report starts from: what was read and what somebody
/// answered. Not what it meant: that is judged anew, so an old check can be held against a new one.
public struct CheckRecord: Sendable, Codable, Equatable, Identifiable {
    /// Goes up when a file could no longer be read by an older version.
    public static let newestFormat = 1

    public let format: Int
    /// When the reading was finished, in whole seconds.
    public let date: Date
    public let appVersion: String
    public let purpose: Purpose
    /// Whether somebody went through the ten minutes for buyers, and not through every test there is.
    public let isQuick: Bool
    public private(set) var lines: [Line]

    public var id: Date { date }

    public init(date: Date, appVersion: String, purpose: Purpose, isQuick: Bool = false, lines: [Line]) {
        format = Self.newestFormat
        self.date = Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
        self.appVersion = appVersion
        self.purpose = purpose
        self.isQuick = isQuick
        self.lines = lines
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        format = try values.decode(Int.self, forKey: .format)
        guard format <= Self.newestFormat else {
            throw DecodingError.dataCorruptedError(forKey: .format, in: values, debugDescription: "Written by a newer version.")
        }
        date = try values.decode(Date.self, forKey: .date)
        appVersion = try values.decode(String.self, forKey: .appVersion)
        purpose = try values.decode(Purpose.self, forKey: .purpose)
        isQuick = try values.decode(Bool.self, forKey: .isQuick)
        // A line this version does not know is left out, and the rest of the check stays readable.
        lines = try values.decode([Known].self, forKey: .lines).compactMap(\.line)
    }

    private struct Known: Decodable {
        let line: Line?
        init(from decoder: Decoder) throws { line = try? Line(from: decoder) }
    }

    public func reading(_ id: CheckID) -> Reading? { lines.first { $0.id == id }?.reading }

    public func board(for purpose: Purpose? = nil) -> Board {
        Board(Dictionary(grouping: lines, by: \.id.group), purpose: purpose ?? self.purpose)
    }

    // MARK: - What nobody else needs to know

    /// The same check with only the end of its serial number. The one place where something private
    /// is taken out: no other line holds a name, an address or a number that belongs to one Mac or one person.
    public func masked() -> CheckRecord {
        var masked = self
        masked.lines = lines.map { line in
            guard line.id == .serialNumber, let serial = line.reading.text else { return line }
            return Line(.serialNumber, .text(Self.mask(serial)), source: line.source)
        }
        return masked
    }

    public var isMasked: Bool { reading(.serialNumber)?.text?.contains(Self.dot) ?? true }

    private static let dot: Character = "•"

    static func mask(_ serial: String) -> String {
        guard serial.count > 4 else { return String(repeating: dot, count: 4) }
        return String(repeating: dot, count: serial.count - 4) + serial.suffix(4)
    }
}
