import Foundation

/// Where the app runs from decides what it may leave behind.
enum Installation {
    /// From a USB disk, a disk image or the Downloads folder the app is a visitor, most likely on
    /// somebody else's Mac: it keeps no settings and writes no file but a report that is asked for.
    static let isPortable = !isTestHost && isPortable(Bundle.main.bundlePath, home: NSHomeDirectory())
    static let isTestHost = NSClassFromString("XCTestCase") != nil

    static func isPortable(_ path: String, home: String) -> Bool {
        !["/Applications/", home + "/Applications/"].contains { path.hasPrefix($0) }
    }

    /// The settings as an installed copy may have left them.
    @MainActor private static let settingsBefore = UserDefaults.standard.persistentDomain(forName: domain) ?? [:]
    private static let domain = Bundle.main.bundleIdentifier ?? ""

    @MainActor static func remember() { _ = settingsBefore }

    /// A save panel makes macOS write the last folder into the settings of the app, even when it was cancelled.
    /// What then remains is an empty file: macOS writes it some seconds after the app has quit.
    @MainActor static func forget() {
        guard isPortable else { return }
        let now = UserDefaults.standard.persistentDomain(forName: domain) ?? [:]
        for key in now.keys where !(now[key] as AnyObject).isEqual(settingsBefore[key]) {
            UserDefaults.standard.set(settingsBefore[key], forKey: key)
        }
    }
}
