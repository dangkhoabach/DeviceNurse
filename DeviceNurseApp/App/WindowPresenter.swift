import AppKit
import SwiftUI

/// Brings the main window forward, or opens it anew after it was closed.
@MainActor
enum WindowPresenter {
    static let mainWindowID = "main"
    /// SwiftUI's own way to open the window, there before any window is.
    static var openWindow: OpenWindowAction?
    static weak var window: NSWindow?

    static func show() {
        if let window, window.isVisible || window.isMiniaturized {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow?(id: mainWindowID)
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// Lets the content run under a transparent title bar, as in the author's other apps.
struct WindowSetup: NSViewRepresentable {
    final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            WindowPresenter.window = window
            window.titlebarAppearsTransparent = true
            window.backgroundColor = Theme.windowColor
            window.styleMask.insert(.fullSizeContentView)
            if Installation.isPortable || Installation.isTestHost {
                WindowSetup.forget(window)
                // The divider only gets its name once the window is up.
                DispatchQueue.main.async { WindowSetup.forget(window) }
            }
            #if DEBUG
            Rehearsal.arrange(window)
            #endif
        }
    }

    /// Where the window and its divider stood is written to the settings by macOS itself, unless they have no name to be written under.
    static func forget(_ window: NSWindow) {
        window.isRestorable = false
        window.setFrameAutosaveName("")
        func clear(_ view: NSView) {
            (view as? NSSplitView)?.autosaveName = nil
            view.subviews.forEach(clear)
        }
        if let content = window.contentView { clear(content) }
    }

    func makeNSView(context: Context) -> Finder { Finder() }
    func updateNSView(_ view: Finder, context: Context) {}
}
