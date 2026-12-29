import DeviceNurseCore
import Foundation
import Testing
@testable import DeviceNurse

/// What only holds in the finished app, not in the package on its own.
@MainActor
struct AppTests {
    @Test func theAppCarriesTheModelTable() throws {
        #expect(try !ModelCatalog.load().models.isEmpty)
    }

    @Test func onlyAnInstalledCopyKeepsAnything() {
        #expect(!Installation.isPortable("/Applications/DeviceNurse.app", home: "/Users/me"))
        #expect(!Installation.isPortable("/Users/me/Applications/DeviceNurse.app", home: "/Users/me"))
        for path in ["/Volumes/USB/DeviceNurse.app", "/Users/me/Downloads/DeviceNurse.app", "/Volumes/USB/Applications/DeviceNurse.app",
                     "/private/var/folders/xy/AppTranslocation/1/d/DeviceNurse.app"] {
            #expect(Installation.isPortable(path, home: "/Users/me"), "\(path)")
        }
    }

    @Test func aVisitorAsksAsABuyerAndKeepsNothing() throws {
        let visitor = Preferences(nil)
        #expect(visitor.purpose == .buying)

        // Named by a path, the settings are a file there: in the library an emptied one would stay behind.
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try #require(UserDefaults(suiteName: folder.appending(path: "settings").path))
        let owner = Preferences(defaults)
        #expect(owner.purpose == .owning)
        owner.purpose = .buying
        owner.language = .vi
        #expect(Preferences(defaults).purpose == .buying)
        #expect(Preferences(defaults).language == .vi)
    }
}
