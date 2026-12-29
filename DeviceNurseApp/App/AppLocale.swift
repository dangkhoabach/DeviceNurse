import Foundation

/// The app's own language, chosen in Settings apart from the system's. Views
/// follow it through `\.locale` on the root views.
enum AppLocale: String, CaseIterable, Identifiable {
    case en, vi

    var id: Self { self }
    var locale: Locale { Locale(identifier: rawValue) }

    static var systemDefault: AppLocale { Locale.current.language.languageCode?.identifier == "vi" ? .vi : .en }

    @MainActor static var selected: AppLocale { Preferences.shared.language ?? systemDefault }

    /// For text built as a `String`: `String(localized:)` alone reads the
    /// system's language and ignores `\.locale`.
    @MainActor static var bundle: Bundle {
        Bundle.main.path(forResource: selected.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

/// Text for menus, alerts and AppKit, in the app's language.
@MainActor func words(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: AppLocale.bundle, locale: AppLocale.selected.locale)
}
