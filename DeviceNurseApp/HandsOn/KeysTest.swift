import AppKit
import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

/// The keyboard of this Mac, lit until every key has answered.
struct KeysTest: View {
    @State private var log = KeyLog(KeyboardMap(BuiltInKeyboard.shape ?? .ansi))
    @State private var sawOther = false

    var body: some View {
        VStack(spacing: 16) {
            KeyboardView(start: log, changed: { log = $0; note($0) }, pressedElsewhere: { sawOther = true })
                .aspectRatio(KeyboardMap.width / KeyboardMap.height, contentMode: .fit)
                .frame(maxWidth: 860)
                .accessibilityElement().accessibilityLabel(Text("Keyboard"))
                .accessibilityValue(Text(verbatim: words("\(log.missing.count) keys left")))
            HStack(spacing: 24) {
                Finding(text: log.isComplete ? words("Every key answered") : words("\(log.missing.count) keys left"), verdict: log.isComplete ? .good : .untested)
                if !log.faulty.isEmpty { Finding(text: words("Typed twice or stayed down: \(names(log.faulty))"), verdict: .worthALook) }
            }
            Text(sawOther ? "A key of another keyboard was pressed. Only the one of this Mac counts." : "Dashed keys belong to macOS: some never reach an app. Look whether each does its job.")
                .font(.system(size: 12.5)).foregroundStyle(sawOther ? Theme.warning : Theme.muted)
        }
        .padding(20)
        .onAppear { note(log) }
    }

    private func note(_ log: KeyLog) { HandsOn.shared.report(.keys, isReady: log.isComplete, notes: log.lines) }

    private func names(_ codes: Set<Int>) -> String {
        log.map.keys.filter { !$0.codes.allSatisfy { !codes.contains($0) } && !$0.label.isEmpty || $0.codes == [49] && codes.contains(49) }.map { $0.label.isEmpty ? words("Space") : $0.label }.joined(separator: " ")
    }
}

/// Drawn with AppKit, one key at a time: a key has to change colour before the finger leaves it.
private struct KeyboardView: NSViewRepresentable {
    let start: KeyLog
    let changed: (KeyLog) -> Void
    let pressedElsewhere: () -> Void

    func makeNSView(context: Context) -> KeyboardNSView {
        let view = KeyboardNSView(start)
        view.changed = changed
        view.pressedElsewhere = pressedElsewhere
        return view
    }

    func updateNSView(_ view: KeyboardNSView, context: Context) {}
}

final class KeyboardNSView: NSView {
    private(set) var log: KeyLog
    var changed: (KeyLog) -> Void = { _ in }
    var pressedElsewhere: () -> Void = {}
    private var monitor: Any?

    private static let accent = NSColor(Theme.accent), track = NSColor(Theme.track), lit = Theme.nsColor(light: 0xF6CDE7, dark: 0x5A2448)
    private static let text = NSColor(Theme.text), muted = NSColor(Theme.muted), warning = NSColor(Theme.warning), line = NSColor(Theme.strongLine)

    init(_ log: KeyLog) {
        self.log = log
        super.init(frame: .zero)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in self.map { _ = $0.window?.makeFirstResponder($0) } }
        // Brightness, sound and playback arrive as events of the system, not as keys.
        monitor = NSEvent.addLocalMonitorForEvents(matching: .systemDefined) { [weak self] event in
            if event.subtype.rawValue == 8 {
                let code = KeyboardMap.media(event.data1 >> 16 & 0xFFFF), isDown = event.data1 >> 8 & 0xFF == 0x0A
                self?.change(code) { isDown ? $0.press(code, at: event.timestamp, isRepeat: event.data1 & 1 == 1) : $0.release(code) }
            }
            return event
        }
    }

    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }

    override func keyDown(with event: NSEvent) {
        guard isOwn(event) else { return }
        change(Int(event.keyCode)) { $0.press(Int(event.keyCode), at: event.timestamp, isRepeat: event.isARepeat) }
    }

    override func keyUp(with event: NSEvent) { change(Int(event.keyCode)) { $0.release(Int(event.keyCode)) } }

    /// ⌘ with another key: the menu would take it, and the key would look dead.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, window?.firstResponder === self else { return false }
        keyDown(with: event)
        // macOS sends no `keyUp` while ⌘ is down.
        change(Int(event.keyCode)) { $0.release(Int(event.keyCode)) }
        return true
    }

    override func flagsChanged(with event: NSEvent) {
        guard isOwn(event) else { return }
        let code = Int(event.keyCode)
        // One bit for each key, left and right apart (IOLLEvent.h).
        let bits: [Int: UInt] = [59: 0x1, 56: 0x2, 60: 0x4, 55: 0x8, 54: 0x10, 58: 0x20, 61: 0x40, 62: 0x2000, 63: NSEvent.ModifierFlags.function.rawValue]
        let isDown = bits[code].map { event.modifierFlags.rawValue & $0 != 0 }
        change(code) { log in
            if isDown != false { log.press(code, at: event.timestamp) }
            // Caps Lock only says that it was pressed.
            if isDown != true { log.release(code) }
        }
    }

    private func isOwn(_ event: NSEvent) -> Bool {
        guard let own = BuiltInKeyboard.type, let type = event.cgEvent?.getIntegerValueField(.keyboardEventKeyboardType), type != 0, type != own else { return true }
        pressedElsewhere()
        return false
    }

    private func change(_ code: Int, _ body: (inout KeyLog) -> Void) {
        let faulty = log.faulty
        body(&log)
        for key in log.map.keys where key.codes.contains(code) || key.codes.contains(where: log.faulty.symmetricDifference(faulty).contains) { setNeedsDisplay(frame(of: key)) }
        changed(log)
    }

    private func frame(of key: KeyboardMap.Key) -> NSRect {
        let unit = min(bounds.width / KeyboardMap.width, bounds.height / KeyboardMap.height)
        return NSRect(x: key.x * unit, y: key.y * unit, width: key.width * unit, height: key.height * unit).insetBy(dx: 2.5, dy: key.height < 1 ? 1.5 : 2.5)
    }

    override func draw(_ dirtyRect: NSRect) {
        for key in log.map.keys {
            let frame = frame(of: key)
            guard frame.insetBy(dx: -1, dy: -1).intersects(dirtyRect) else { continue }
            let isDown = key.codes.contains { log.down[$0] != nil }, isFaulty = key.codes.contains(where: log.faulty.contains), hasAnswered = log.hasAnswered(key)
            let shape = NSBezierPath(roundedRect: frame.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
            (isFaulty ? Self.warning : isDown ? Self.accent : hasAnswered ? Self.track.withAlphaComponent(0.55) : key.isOptional ? .clear : Self.lit).setFill()
            shape.fill()
            if key.isOptional, !hasAnswered, !isDown {
                shape.setLineDash([3, 3], count: 2, phase: 0)
                Self.line.setStroke()
                shape.stroke()
            }
            let isStrong = isDown || isFaulty
            let label = NSAttributedString(string: key.label, attributes: [
                .font: NSFont.systemFont(ofSize: min(frame.height * 0.62, key.height < 1 || key.label.count > 1 ? 11 : 15), weight: .medium),
                .foregroundColor: isStrong ? NSColor(Theme.onSeal) : hasAnswered || key.isOptional ? Self.muted : Self.text,
            ])
            let size = label.size()
            label.draw(at: NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
        }
    }
}
