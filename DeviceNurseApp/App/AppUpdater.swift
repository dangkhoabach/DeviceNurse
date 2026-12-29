import Foundation
import Sparkle

/// Sparkle, which reads `SUFeedURL` and `SUPublicEDKey` from Info.plist.
///
/// Whether it checks on its own is the user's answer: Info.plist does not say,
/// so Sparkle asks on the second launch and keeps the reply, which Settings
/// shows and changes.
@MainActor
enum AppUpdater {
    /// On somebody else's Mac the app connects to nothing and leaves nothing, so only an installed copy has updates.
    /// A build without a key has nothing to check them against.
    static let isAvailable = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil && !Installation.isPortable && !Installation.isTestHost

    private static let controller = SPUStandardUpdaterController(startingUpdater: isAvailable, updaterDelegate: nil, userDriverDelegate: nil)

    static func start() { if isAvailable { _ = controller } }

    static var checksByItself: Bool {
        get { isAvailable && controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    static func checkForUpdates() { controller.checkForUpdates(nil) }
}
