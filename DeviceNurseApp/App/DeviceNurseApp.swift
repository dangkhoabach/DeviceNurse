import SwiftUI

@main
struct DeviceNurseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    private let navigation = Navigation.shared, checkup = Checkup.shared

    var body: some Scene {
        let _ = WindowPresenter.openWindow = openWindow
        Window(Text(verbatim: "DeviceNurse"), id: WindowPresenter.mainWindowID) {
            ContentView().environment(\.locale, AppLocale.selected.locale)
        }
        .defaultSize(width: 1180, height: 760)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified(showsTitle: false))
        // The menu is outside the window's `\.locale`: its titles come from the table of the app's own language.
        .commands {
            CommandGroup(replacing: .appInfo) { Button(words("About DeviceNurse")) { AboutWindow.show() } }
            if AppUpdater.isAvailable { CommandGroup(after: .appInfo) { Button(words("Check for Updates…")) { AppUpdater.checkForUpdates() } } }
            CommandGroup(replacing: .appSettings) {
                Button(words("Settings…")) { WindowPresenter.show(); navigation.page = .settings }.keyboardShortcut(",")
            }
            CommandGroup(replacing: .newItem) {
                Button(words("Save Report…")) { WindowPresenter.show(); navigation.page = .report(of: nil) }.keyboardShortcut("s")
            }
            CommandGroup(before: .toolbar) {
                Button(words("Read Again")) { checkup.read() }.keyboardShortcut("r").disabled(checkup.isReading)
                Divider()
            }
            CommandMenu(words("Go")) {
                Button(words("Overview")) { navigation.page = .overview }.keyboardShortcut("1")
                Button(words("Quick Check")) { navigation.page = .quick }.keyboardShortcut("k")
                ForEach(Array(Navigation.groups.enumerated()), id: \.element) { index, group in
                    // 2 to 9, then 0. There are no keys for more pages than that.
                    Button(Wording.name(group)) { navigation.page = .group(group) }.keyboardShortcut(index < 9 ? KeyboardShortcut(KeyEquivalent(Character("\((index + 2) % 10)"))) : nil)
                }
                if History.shared.keepsChecks { Button(words("Earlier Checks")) { navigation.page = .history } }
            }
        }
    }
}
