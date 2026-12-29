import AppKit
import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

/// Counts the pictures the screen really shows, while a bar crosses it for the eyes.
struct SmoothnessTest: View {
    private enum State { case running, away, measured(Double, promised: Double) }
    @SwiftUI.State private var state = State.running
    @SwiftUI.State private var run = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 22) {
            if case .away = state {
                Obstacle(symbol: "rectangle.on.rectangle", title: words("This window is not on the built-in screen"),
                         advice: words("Move it there and keep it in sight, then measure again."), button: ("Measure Again", { again() }))
            } else {
                MovingBar(showsBar: !reduceMotion) { measured, promised in
                    guard let measured else { return state = .away }
                    state = .measured(measured, promised: promised)
                    HandsOn.shared.report(.screenSmoothness, isReady: FrameRate.reaches(promised, measured), notes: [Line(.screenMeasuredRate, .number(measured.rounded()))])
                }
                .id(run)
                .frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 12)).padding(.horizontal, 24)
                if case .measured(let rate, let promised) = state {
                    let isFine = FrameRate.reaches(promised, rate)
                    Finding(text: words("\(Int(rate.rounded())) pictures a second, of \(Int(promised))"), verdict: isFine ? .good : .worthALook)
                    if !isFine, ProcessInfo.processInfo.isLowPowerModeEnabled {
                        Text("Low Power Mode holds the screen back. Switch it off in System Settings › Battery, then measure again.")
                            .font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                    }
                } else {
                    Finding(text: words("Counting…"))
                }
                Button("Measure Again") { again() }.sideButton()
            }
        }
    }

    private func again() {
        state = .running
        run += 1
    }
}

private struct MovingBar: NSViewRepresentable {
    let showsBar: Bool
    /// Without a number when the screen never asked for a picture.
    let done: (Double?, Double) -> Void

    func makeNSView(context: Context) -> BarView { BarView(showsBar: showsBar, done: done) }
    func updateNSView(_ view: BarView, context: Context) {}

    final class BarView: NSView {
        private static let seconds = 3.0
        private let bar = CALayer()
        private let done: (Double?, Double) -> Void
        private var link: CADisplayLink?
        private var times: [Double] = []

        init(showsBar: Bool, done: @escaping (Double?, Double) -> Void) {
            self.done = done
            super.init(frame: .zero)
            wantsLayer = true
            layer?.backgroundColor = NSColor.black.cgColor
            bar.backgroundColor = NSColor.white.cgColor
            bar.isHidden = !showsBar
            layer?.addSublayer(bar)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return stop() }
            // The window is on its screen only after this turn of the run loop.
            DispatchQueue.main.async { [weak self] in self?.start() }
        }

        private func start() {
            guard let window, let screen = window.screen, screen == BuiltInScreen.current else { return done(nil, 0) }
            times.reserveCapacity(Int(Self.seconds) * 130)
            let link = displayLink(target: self, selector: #selector(frame(_:)))
            let rate = Float(screen.maximumFramesPerSecond)
            link.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate)
            link.add(to: .main, forMode: .common)
            self.link = link
            // Behind another window the screen asks for nothing.
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.seconds * 2) { [weak self] in
                guard let self, self.link != nil else { return }
                self.stop()
                self.done(nil, 0)
            }
        }

        @objc private func frame(_ link: CADisplayLink) {
            times.append(link.timestamp)
            let elapsed = link.timestamp - times[0], height = bounds.height
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let part = (elapsed / 1.5).truncatingRemainder(dividingBy: 1)
            bar.frame = CGRect(x: part * (bounds.width + 60) - 60, y: 0, width: 60, height: height)
            CATransaction.commit()
            guard elapsed >= Self.seconds else { return }
            let promised = Double(window?.screen?.maximumFramesPerSecond ?? 60)
            stop()
            done(FrameRate.measured(times), promised)
        }

        private func stop() {
            link?.invalidate()
            link = nil
        }
    }
}

/// Follows the brightness while somebody presses the keys. The app itself never sets it.
struct BrightnessTest: View {
    /// Far enough apart that it was not the light sensor.
    private static let enough = 0.25
    @State private var now: Double?
    @State private var range: ClosedRange<Double>?
    @State private var hasScreen = true

    var body: some View {
        Group {
            if !hasScreen {
                NoScreen { hasScreen = BuiltInScreen.current != nil }
            } else {
                VStack(spacing: 18) {
                    HStack(spacing: 14) {
                        Image(systemName: "sun.min").foregroundStyle(Theme.muted)
                        RangeBar(value: now ?? 0, range: range ?? 0...0)
                        Image(systemName: "sun.max").foregroundStyle(Theme.muted)
                    }
                    .font(.system(size: 22)).frame(maxWidth: 520).accessibilityHidden(true)
                    Text(verbatim: now.map { Wording.percent($0 * 100) } ?? "–").font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
                    Finding(text: isDone ? words("The keys change the brightness") : words("Press them a few times in both directions"), verdict: isDone ? .good : .untested)
                }
                .padding(24)
            }
        }
        .task {
            await watch({ await BuiltInScreen.brightness }) { value in
                hasScreen = BuiltInScreen.current != nil
                guard let value else { return }
                now = value
                range = min(range?.lowerBound ?? value, value)...max(range?.upperBound ?? value, value)
                if isDone { HandsOn.shared.report(.screenBrightnessKeys, isReady: true) }
            }
        }
    }

    private var isDone: Bool { range.map { $0.upperBound - $0.lowerBound >= Self.enough } ?? false }
}

/// Where a value is, and everywhere it has been.
struct RangeBar: View {
    let value: Double
    let range: ClosedRange<Double>

    var body: some View {
        GeometryReader { space in
            let width = space.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(Theme.accent.opacity(0.45)).frame(width: max(12, width * (range.upperBound - range.lowerBound))).offset(x: min(width - 12, width * range.lowerBound))
                Circle().fill(Theme.accentText).frame(width: 18, height: 18).offset(x: (width - 18) * min(1, max(0, value)))
            }
        }
        .frame(height: 12)
    }
}
