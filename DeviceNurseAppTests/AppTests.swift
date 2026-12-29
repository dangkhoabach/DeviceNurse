import DeviceNurseCore
import Testing

/// What only holds in the finished app, not in the package on its own.
struct AppTests {
    @Test func theAppCarriesTheModelTable() throws {
        #expect(try !ModelCatalog.load().models.isEmpty)
    }
}
