import AppKit
import DeviceNurseCore
import SwiftUI

/// The trackpad as a field of squares that fill where a finger has been.
struct TrackpadTest: View {
    enum Gesture: CaseIterable { case click, rightClick, forceClick, scroll, pinch, rotate }

    @State private var grid = TouchGrid()
    @State private var gestures: Set<Gesture> = []

    var body: some View {
        VStack(spacing: 16) {
            TrackpadView(touched: { grid = $0; note() }, made: { if gestures.insert($0).inserted { note() } })
                .aspectRatio(Double(TouchGrid.columns) / Double(TouchGrid.rows), contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .accessibilityElement().accessibilityLabel(Text("Trackpad")).accessibilityValue(Text(verbatim: Wording.percent(grid.percent)))
            HStack(spacing: 18) {
                Finding(text: words("\(Wording.percent(grid.percent)) of the surface"), verdict: grid.isComplete ? .good : .untested)
                ForEach(Gesture.allCases, id: \.self) { gesture in
                    let isMade = gestures.contains(gesture)
                    HStack(spacing: 5) {
                        Image(systemName: isMade ? "checkmark.circle.fill" : "circle").foregroundStyle(isMade ? Theme.good : Theme.muted)
                        Text(verbatim: name(gesture)).foregroundStyle(isMade ? Theme.text : Theme.muted)
                    }
                    .font(.system(size: 12.5)).accessibilityElement(children: .combine).accessibilityAddTraits(isMade ? .isSelected : [])
                }
            }
            .lineLimit(1)
        }
        .padding(20)
    }

    private func note() {
        // The other gestures can be switched off in System Settings.
        HandsOn.shared.report(.trackpad, isReady: grid.isComplete && gestures.contains(.click), notes: [Line(.trackpadArea, .number(grid.percent))])
    }

    private func name(_ gesture: Gesture) -> String {
        switch gesture {
        case .click: words("Click")
        case .rightClick: words("Right click")
        case .forceClick: words("Hard press")
        case .scroll: words("Scroll")
        case .pinch: words("Pinch")
        case .rotate: words("Rotate")
        }
    }
}

private struct TrackpadView: NSViewRepresentable {
    let touched: (TouchGrid) -> Void
    let made: (TrackpadTest.Gesture) -> Void

    func makeNSView(context: Context) -> TrackpadNSView { TrackpadNSView(touched: touched, made: made) }
    func updateNSView(_ view: TrackpadNSView, context: Context) {}
}

final class TrackpadNSView: NSView {
    private let touched: (TouchGrid) -> Void
    private let made: (TrackpadTest.Gesture) -> Void
    private var grid = TouchGrid()
    private var fingers: [ObjectIdentifier: (x: Double, y: Double)] = [:]
    private static let lit = Theme.nsColor(light: 0xF6CDE7, dark: 0x5A2448), done = NSColor(Theme.track), finger = NSColor(Theme.accent)

    init(touched: @escaping (TouchGrid) -> Void, made: @escaping (TrackpadTest.Gesture) -> Void) {
        self.touched = touched
        self.made = made
        super.init(frame: .zero)
        allowedTouchTypes = .indirect
        wantsRestingTouches = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func touchesBegan(with event: NSEvent) { follow(event) }
    override func touchesMoved(with event: NSEvent) { follow(event) }
    override func touchesEnded(with event: NSEvent) { follow(event) }
    override func touchesCancelled(with event: NSEvent) { follow(event) }

    private func follow(_ event: NSEvent) {
        let before = grid
        var now: [ObjectIdentifier: (x: Double, y: Double)] = [:]
        for touch in event.touches(matching: .touching, in: self) {
            let id = ObjectIdentifier(touch.identity as AnyObject), place = (x: Double(touch.normalizedPosition.x), y: Double(touch.normalizedPosition.y))
            grid.touch(from: fingers[id] ?? place, to: place)
            now[id] = place
        }
        fingers = now
        needsDisplay = true
        if grid != before { touched(grid) }
    }

    // A mouse has no pressure and is no touch device: it does not count.
    override func pressureChange(with event: NSEvent) {
        if event.stage >= 1 { made(.click) }
        if event.stage >= 2 { made(.forceClick) }
    }
    override func mouseDown(with event: NSEvent) { if event.subtype == .touch { made(.click) } }
    override func rightMouseDown(with event: NSEvent) { if event.subtype == .touch { made(.rightClick) } }
    override func scrollWheel(with event: NSEvent) { if event.phase == .changed { made(.scroll) } }
    override func magnify(with event: NSEvent) { if event.phase == .changed { made(.pinch) } }
    override func rotate(with event: NSEvent) { if event.phase == .changed { made(.rotate) } }

    override func draw(_ dirtyRect: NSRect) {
        let width = bounds.width / Double(TouchGrid.columns), height = bounds.height / Double(TouchGrid.rows)
        for index in 0..<TouchGrid.columns * TouchGrid.rows {
            (grid.touched.contains(index) ? Self.done : Self.lit).setFill()
            let field = NSRect(x: Double(index % TouchGrid.columns) * width, y: Double(index / TouchGrid.columns) * height, width: width, height: height)
            NSBezierPath(roundedRect: field.insetBy(dx: 2, dy: 2), xRadius: 5, yRadius: 5).fill()
        }
        Self.finger.setFill()
        for place in fingers.values { NSBezierPath(ovalIn: NSRect(x: place.x * bounds.width - 14, y: place.y * bounds.height - 14, width: 28, height: 28)).fill() }
    }
}
