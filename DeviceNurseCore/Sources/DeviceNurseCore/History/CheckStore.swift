import Foundation

/// The checks that are kept, one file each. To delete a check is to delete its file.
public struct CheckStore: Sendable {
    public let folder: URL

    public init(folder: URL) { self.folder = folder }

    /// Always masked: the whole serial number is on the Mac itself, and not needed twice.
    public func save(_ record: CheckRecord) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(record.masked()).write(to: file(of: record.date), options: .atomic)
    }

    /// The newest first. A file that can't be read is left alone and not listed.
    public func load() -> [CheckRecord] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(CheckRecord.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }

    /// Its name is its moment in UTC, so that no two checks share one when the clocks change.
    public func file(of date: Date) -> URL {
        folder.appending(path: date.formatted(.iso8601.dateSeparator(.dash).timeSeparator(.omitted)) + ".json")
    }
}
