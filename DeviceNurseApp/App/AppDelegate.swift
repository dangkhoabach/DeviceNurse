import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        Installation.remember()
        #if DEBUG
        Rehearsal.prepare()
        #endif
        NSApp.appearance = Preferences.shared.appearance.look
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !Installation.isTestHost else { return }
        AppUpdater.start()
        // macOS remembers a window that was closed before quitting, and would open the app without any.
        DispatchQueue.main.async { if WindowPresenter.window?.isVisible != true { WindowPresenter.show() } }
    }

    func applicationWillTerminate(_ notification: Notification) {
        LoadTest.shared.quit()
        Installation.forget()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
