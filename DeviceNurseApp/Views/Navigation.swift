import DeviceNurseCore
import Observation

/// What the window shows.
@MainActor
@Observable
final class Navigation {
    enum Page: Hashable { case overview, group(CheckGroup), settings }
    enum Sheet: String, Identifiable { case seller, certainty; var id: Self { self } }

    static let shared = Navigation()
    static let groups: [CheckGroup] = CheckGroup.allCases

    var page = Page.overview
    var sheet: Sheet?
    /// The lines that show where they come from and what they mean.
    var open: Set<CheckID> = []
}
