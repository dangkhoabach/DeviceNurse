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
}
