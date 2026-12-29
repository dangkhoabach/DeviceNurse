import AppKit
import DeviceNurseCore
import Observation

/// What is set in Settings.
@MainActor
@Observable
final class Preferences {
    enum Appearance: String, CaseIterable {
        case system, light, dark

        var look: NSAppearance? {
            switch self {
            case .system: nil
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
        }
    }

    static let shared = Preferences(Installation.isPortable || Installation.isTestHost ? nil : .standard)

    /// `nil`: nothing is kept.
    private let defaults: UserDefaults?

    var language: AppLocale? { didSet { defaults?.set(language?.rawValue, forKey: "language") } }
    var appearance: Appearance { didSet { defaults?.set(appearance.rawValue, forKey: "appearance"); NSApp.appearance = appearance.look } }
    /// Who the check is for.
    var purpose: Purpose { didSet { defaults?.set(purpose.rawValue, forKey: "purpose") } }

    init(_ defaults: UserDefaults?) {
        self.defaults = defaults
        language = defaults?.string(forKey: "language").flatMap(AppLocale.init)
        appearance = defaults?.string(forKey: "appearance").flatMap(Appearance.init) ?? .system
        // Somebody who installs the app does so on a Mac of their own.
        purpose = defaults?.string(forKey: "purpose").flatMap(Purpose.init) ?? (defaults == nil ? .buying : .owning)
    }
}
