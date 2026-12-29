import AppKit
import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

/// What the whole screen shows while somebody looks for faults. Drawn, never stored.
enum ScreenPicture: Hashable {
    case plain(UInt32)
    case ramp
    case checkerboard

    static let spots: [Self] = [.plain(0xFFFFFF), .plain(0x000000), .plain(0xFF0000), .plain(0x00FF00), .plain(0x0000FF)]
    static let evenness: [Self] = [.plain(0x808080), .plain(0x333333), .ramp, .checkerboard]

    /// What the page shows of it.
    @MainActor var small: NSImage {
        NSImage(size: NSSize(width: 104, height: 66), flipped: false) { bounds in
            NSGraphicsContext.current.map { draw(in: bounds, $0.cgContext) }
            return true
        }
    }

    func draw(in bounds: CGRect, _ context: CGContext) {
        func grey(_ level: CGFloat) -> CGColor { CGColor(gray: level, alpha: 1) }
        switch self {
        case .plain(let hex):
            context.setFillColor(Theme.nsColor(light: hex, dark: hex).cgColor)
            context.fill(bounds)
        case .ramp:
            let colors = [grey(0), grey(1)] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2), colors: colors, locations: nil) else { return }
            context.drawLinearGradient(gradient, start: CGPoint(x: bounds.minX, y: 0), end: CGPoint(x: bounds.maxX, y: 0), options: [])
        case .checkerboard:
            context.setFillColor(grey(1))
            context.fill(bounds)
            context.setFillColor(grey(0))
            let side = bounds.width / 16
            for column in 0..<16 {
                for row in 0...Int(bounds.height / side) where (column + row).isMultiple(of: 2) {
                    context.fill(CGRect(x: bounds.minX + CGFloat(column) * side, y: bounds.minY + CGFloat(row) * side, width: side, height: side).intersection(bounds))
                }
            }
        }
    }
}

/// Covers the built-in screen, menu bar and notch included, with one picture after the other.
@MainActor
final class PictureWindow: NSWindow {
    private static var open: PictureWindow?

    private let pictures: [ScreenPicture]
    private let seen: (Int) -> Void
    private let canvas = Canvas()
    private let hint = NSTextField(labelWithString: "")
    private var index = 0

    static func show(_ pictures: [ScreenPicture], on screen: NSScreen, seen: @escaping (Int) -> Void) {
        open?.leave()
        let window = PictureWindow(pictures, screen, seen)
        open = window
        window.makeKeyAndOrderFront(nil)
        NSCursor.hide()
    }

    private init(_ pictures: [ScreenPicture], _ screen: NSScreen, _ seen: @escaping (Int) -> Void) {
        self.pictures = pictures
        self.seen = seen
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        animationBehavior = .none
        contentView = canvas
        hint.stringValue = words("Space: next picture · Esc: leave")
        hint.font = .systemFont(ofSize: 15, weight: .medium)
        hint.textColor = .white
        hint.wantsLayer = true
        hint.layer?.backgroundColor = NSColor(white: 0, alpha: 0.7).cgColor
        hint.sizeToFit()
        hint.setFrameOrigin(NSPoint(x: (screen.frame.width - hint.frame.width) / 2, y: 60))
        canvas.addSubview(hint)
        // Long enough to read, and gone before anybody looks for a dead pixel under it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.hint.removeFromSuperview() }
        turn(to: 0)
    }

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: leave()
        case 123, 126: turn(to: max(0, index - 1))
        default: if !event.isARepeat { turn(to: index + 1) }
        }
    }

    override func mouseDown(with event: NSEvent) { turn(to: index + 1) }

    /// Another app came to the front: nobody is looking at the pictures any more.
    override func resignKey() {
        super.resignKey()
        if Self.open === self { leave() }
    }

    private func turn(to next: Int) {
        guard pictures.indices.contains(next) else { return leave() }
        index = next
        canvas.picture = pictures[next]
        seen(next)
    }

    private func leave() {
        Self.open = nil
        NSCursor.unhide()
        orderOut(nil)
    }

    private final class Canvas: NSView {
        var picture = ScreenPicture.plain(0) { didSet { needsDisplay = true } }
        override func draw(_ dirtyRect: NSRect) { NSGraphicsContext.current.map { picture.draw(in: bounds, $0.cgContext) } }
    }
}

struct PicturesTest: View {
    let id: CheckID
    let pictures: [ScreenPicture]
    @State private var seen: Set<Int> = []
    @State private var hasScreen = true

    var body: some View {
        if hasScreen {
            VStack(spacing: 22) {
                HStack(spacing: 14) {
                    ForEach(Array(pictures.enumerated()), id: \.offset) { index, picture in
                        VStack(spacing: 8) {
                            Image(nsImage: picture.small)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.strongLine))
                                .accessibilityHidden(true)
                            Seal(verdict: seen.contains(index) ? .good : .untested, size: 15).accessibilityHidden(true)
                        }
                    }
                }
                Button(seen.isEmpty ? "Show the Pictures" : "Show Them Again") { show() }.sideButton().controlSize(.large)
                Text("They cover the whole screen. Space shows the next one, Esc leaves.").font(.system(size: 12.5)).foregroundStyle(Theme.muted)
            }
            .onAppear { hasScreen = BuiltInScreen.current != nil }
        } else {
            NoScreen { hasScreen = BuiltInScreen.current != nil }
        }
    }

    private func show() {
        guard let screen = BuiltInScreen.current else { return hasScreen = false }
        PictureWindow.show(pictures, on: screen) { index in
            seen.insert(index)
            HandsOn.shared.report(id, isReady: seen.count == pictures.count)
        }
    }
}

/// The lid is closed and another screen is in use.
struct NoScreen: View {
    let again: () -> Void

    var body: some View {
        Obstacle(symbol: "laptopcomputer.slash", title: words("The built-in screen is off"), advice: words("Open the lid. A screen that is plugged in is not part of this Mac."), button: ("Look Again", again))
    }
}
