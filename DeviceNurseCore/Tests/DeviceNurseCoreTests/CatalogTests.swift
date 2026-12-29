import DeviceNurseCore
import Testing

struct CatalogTests {
    @Test func everyRowIsWholeAndSourced() throws {
        let catalog = try ModelCatalog.load()
        let sources = Set(catalog.sources.map(\.id))
        let identifiers = catalog.models.flatMap(\.identifiers)
        #expect(Set(identifiers).count == identifiers.count)
        for model in catalog.models {
            #expect(!model.names.isEmpty && (14...27).contains(model.newestMacOS), "\(model.identifiers)")
            #expect(!model.sources.isEmpty && sources.isSuperset(of: model.sources), "\(model.identifiers)")
        }
        #expect(catalog.sources.allSatisfy { $0.url.hasPrefix("https://support.apple.com/") })
    }

    @Test func knowsMacsOfEveryKind() throws {
        let catalog = try ModelCatalog.load()
        #expect(catalog.model("Mac15,6")?.names == ["MacBook Pro (14-inch, Nov 2023)"])
        #expect(catalog.model("Mac15,6")?.newestMacOS == 27)
        #expect(catalog.model("MacBookPro16,1")?.newestMacOS == 26)
        #expect(catalog.model("MacBookPro16,1")?.hasT2 == true)
        #expect(catalog.model("MacBookAir8,1")?.newestMacOS == 14)
        #expect(catalog.model("iMac19,1")?.hasT2 == false)
        #expect(catalog.model("MacBookPro15,1")?.names.count == 2)
        #expect(catalog.model("Mac99,1") == nil)
    }
}
