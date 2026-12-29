import Foundation

/// Names of Macs and the newest macOS each can run, from Apple's own pages (named in the file).
/// Apple silicon tells its own name; an Intel Mac only knows its identifier.
public struct ModelCatalog: Sendable, Decodable {
    public struct Source: Sendable, Decodable {
        public var id: String
        public var url: String
        public var opened: String
    }

    public struct Model: Sendable, Decodable, Equatable {
        public var identifiers: [String]
        /// More than one where Apple gives two models the same identifier.
        public var names: [String]
        /// The newest macOS, by its first number.
        public var newestMacOS: Int
        public var hasT2: Bool
        public var sources: [String]
    }

    public var sources: [Source]
    public var models: [Model]

    public static func load() throws -> ModelCatalog {
        guard let url = Bundle.module.url(forResource: "models", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(ModelCatalog.self, from: Data(contentsOf: url))
    }

    public func model(_ identifier: String) -> Model? {
        models.first { $0.identifiers.contains(identifier) }
    }
}
