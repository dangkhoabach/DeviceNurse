import Foundation

/// The app's own language, chosen in Settings apart from the system's. Views
/// follow it through `\.locale` on the root views.
enum AppLocale: String, CaseIterable, Identifiable {
    case en, vi

    var id: Self { self }
    var locale: Locale { Locale(identifier: rawValue) }

    static var systemDefault: AppLocale { Locale.current.language.languageCode?.identifier == "vi" ? .vi : .en }

    @MainActor static var selected: AppLocale { borrowed ?? Preferences.shared.language ?? systemDefault }

    /// A report can have another language than the app: everything asked for within `body` comes in that one.
    @MainActor static func speaking<Result>(_ language: AppLocale, _ body: () -> Result) -> Result {
        borrowed = language
        defer { borrowed = nil }
        return body()
    }

    @MainActor private static var borrowed: AppLocale?

    /// For text built as a `String`: `String(localized:)` alone reads the
    /// system's language and ignores `\.locale`.
    @MainActor static var bundle: Bundle { bundles[selected] ?? .main }

    /// Looked up once: a page asks for a hundred texts.
    private static let bundles = Dictionary(uniqueKeysWithValues: allCases.compactMap { language in
        Bundle.main.path(forResource: language.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)).map { (language, $0) }
    })
}

/// Text for menus, alerts and AppKit, in the app's language.
@MainActor func words(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: AppLocale.bundle, locale: AppLocale.selected.locale)
}
