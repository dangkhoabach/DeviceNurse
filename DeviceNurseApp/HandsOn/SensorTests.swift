import DeviceNurseCore
import DeviceNurseReaders
import LocalAuthentication
import SwiftUI

/// Every socket of this Mac, lit until something was plugged into it.
struct PortsTest: View {
    @State private var ports: [Socket] = []
    @State private var answered: Set<String> = []
    @State private var isRead = false

    var body: some View {
        Group {
            if isRead, ports.isEmpty {
                Obstacle(symbol: "cable.connector", title: words("This Mac does not name its ports"), advice: words("Plug something into each of them and look whether it works: a charger, a USB disk, a screen."))
            } else {
                VStack(spacing: 24) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 14)], spacing: 14) {
                        ForEach(ports) { socket($0) }
                    }
                    .frame(maxWidth: 640)
                    let left = ports.filter { $0.isUSBC && !answered.contains($0.name) }.count
                    Finding(text: left == 0 ? words("Every USB-C port answered") : words("\(left) USB-C ports left"), verdict: left == 0 ? .good : .untested)
                    Text("HDMI, MagSafe and the card slot count too, if you have something that fits.").font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
        }
        .task {
            await watch({ Ports.read() }) { now in
                isRead = true
                if ports != now { ports = now }
                let new = answered.union(now.filter(\.isInUse).map(\.name))
                if new != answered { answered = new }
                let names = now.filter { answered.contains($0.name) }.map(\.name).joined(separator: ", ")
                HandsOn.shared.report(.ports, isReady: now.filter(\.isUSBC).allSatisfy { answered.contains($0.name) }, notes: now.isEmpty ? [] : [Line(.portsAnswered, .text(names))])
            }
        }
    }

    private func socket(_ port: Socket) -> some View {
        let isDone = answered.contains(port.name)
        return VStack(spacing: 12) {
            RoundedRectangle(cornerRadius: port.isUSBC || port.name.hasPrefix("MagSafe") ? 7 : 3)
                .strokeBorder(isDone ? Theme.good : Theme.accentText, lineWidth: 2)
                .background(isDone ? .clear : Theme.selection, in: RoundedRectangle(cornerRadius: 7))
                .frame(width: port.isUSBC ? 46 : 64, height: 14)
            HStack(spacing: 6) {
                Text(verbatim: port.name).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text)
                if isDone { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good) }
            }
            Text(port.isInUse ? "Something is plugged in" : isDone ? "Answered" : "Not tried").font(.system(size: 11.5)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 16)
        .background(port.isInUse ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(port.isInUse ? Theme.accentText : Theme.strongLine))
        .accessibilityElement(children: .combine)
    }
}

/// The lid drawn from the side, at the angle its sensor gives.
struct LidTest: View {
    /// Enough that it was a hand, and not the sensor's own trembling.
    private static let enough = 25.0
    private static let hinge = CGPoint(x: 210, y: 196), length = 176.0
    @State private var angle: Double?
    @State private var range: ClosedRange<Double>?

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                if let range {
                    Path { path in
                        path.move(to: Self.hinge)
                        path.addArc(center: Self.hinge, radius: Self.length, startAngle: .degrees(180 + range.lowerBound), endAngle: .degrees(180 + range.upperBound), clockwise: false)
                    }
                    .fill(Theme.selection)
                }
                Self.line(0).stroke(Theme.strongLine, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                if let angle { Self.line(angle).stroke(Theme.accentText, style: StrokeStyle(lineWidth: 8, lineCap: .round)) }
            }
            .frame(width: 420, height: 210).accessibilityHidden(true)
            Text(verbatim: angle.map { "\(Wording.count($0.rounded()))°" } ?? "–").font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
            Finding(text: isDone ? words("The angle follows the lid") : words("Move the lid to and fro"), verdict: isDone ? .good : .untested)
        }
        .padding(20)
        .task {
            await watch(every: .milliseconds(60), { LidAngle.read() }) { reading in
                guard let value = reading.number else { return }
                if angle != value { angle = value }
                let wider = min(range?.lowerBound ?? value, value)...max(range?.upperBound ?? value, value)
                if wider != range { range = wider }
                if isDone { HandsOn.shared.report(.lidMovement, isReady: true) }
            }
        }
    }

    /// A line from the hinge. Paths and no Canvas: that one holds 100 MB as long as it is open.
    private static func line(_ degrees: Double) -> Path {
        let radians = degrees * .pi / 180
        return Path { $0.move(to: hinge); $0.addLine(to: CGPoint(x: hinge.x - cos(radians) * length, y: hinge.y - sin(radians) * length)) }
    }

    private var isDone: Bool { range.map { $0.upperBound - $0.lowerBound >= Self.enough } ?? false }
}

/// The light sensor, while a hand covers it.
struct LightTest: View {
    @State private var now: Double?
    @State private var range: ClosedRange<Double>?

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "sun.max").font(.system(size: 60, weight: .light)).foregroundStyle(Theme.accentText)
                .opacity(now.map { value in 0.25 + 0.75 * min(1, value / max(1, range?.upperBound ?? 1)) } ?? 0.25).accessibilityHidden(true)
            Text(verbatim: now.map { "\(Wording.count($0)) lux" } ?? "–").font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
            Finding(text: isDone ? words("It sees the difference") : words("Cover the notch above the screen with a finger"), verdict: isDone ? .good : .untested)
            if let top = range?.upperBound, top < 10 { Text("It is dark here. Shine a light on the notch instead.").font(.system(size: 12.5)).foregroundStyle(Theme.muted) }
        }
        .padding(20)
        .task {
            await watch({ AmbientLight.reading }) { reading in
                guard let value = reading.number else { return }
                if now != value { now = value }
                let wider = min(range?.lowerBound ?? value, value)...max(range?.upperBound ?? value, value)
                if wider != range { range = wider }
                if isDone { HandsOn.shared.report(.lightChange, isReady: true) }
            }
        }
    }

    /// Half the light gone: a cloud does not do that in a few seconds.
    private var isDone: Bool { range.map { $0.upperBound >= 10 && $0.lowerBound <= $0.upperBound / 2 } ?? false }
}

/// Whether the sensor in the keyboard reads a finger. The app learns yes or no, never anything about the finger.
struct TouchIDTest: View {
    private enum Step { case ready, asking, matched, unknown, notSetUp, missing, unavailable }
    @State private var step = Step.ready

    var body: some View {
        Group {
            switch step {
            case .missing:
                Obstacle(symbol: "touchid", title: words("This Mac has no Touch ID"), advice: words("Nothing is wrong with that: not every model has it. Skip this step."))
            case .notSetUp:
                Obstacle(symbol: "touchid", title: words("No fingerprint is set up"), advice: words("Without one macOS does not ask the sensor. Add one in System Settings › Touch ID & Password, or skip this step: it is kept as not tested."), button: ("Look Again", look))
            case .unavailable:
                Obstacle(symbol: "touchid", title: words("Touch ID can’t be used right now"), advice: words("macOS switches it off while the lid is closed, after too many tries and right after a restart."), button: ("Look Again", look))
            default:
                VStack(spacing: 20) {
                    Image(systemName: "touchid").font(.system(size: 72, weight: .light)).foregroundStyle(step == .matched || step == .unknown ? Theme.good : Theme.accentText).accessibilityHidden(true)
                    switch step {
                    case .matched: Finding(text: words("The sensor knows this finger"), verdict: .good)
                    case .unknown: Finding(text: words("The sensor read a finger, though not one it knows. It works."), verdict: .good)
                    default: Finding(text: words("Nobody has touched it yet"))
                    }
                    Button("Ask for a Finger") { ask() }.sideButton().controlSize(.large).disabled(step == .asking)
                }
                .padding(20)
            }
        }
        .onAppear(perform: look)
    }

    private func look() {
        let context = LAContext()
        var error: NSError?
        let canAsk = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        if canAsk { return step = .ready }
        fail(error, context)
    }

    private func ask() {
        step = .asking
        let context = LAContext()
        // Without the button for a password: the finger is the point.
        context.localizedFallbackTitle = ""
        Task {
            do {
                try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: words("check the Touch ID sensor"))
                step = .matched
                HandsOn.shared.report(.touchID, isReady: true)
            } catch {
                fail(error as NSError, context)
            }
        }
    }

    private func fail(_ error: NSError?, _ context: LAContext) {
        switch error.map({ LAError.Code(rawValue: $0.code) }) {
        case .authenticationFailed:
            // It compared a finger and said no, which is all this test asks for.
            step = .unknown
            HandsOn.shared.report(.touchID, isReady: true)
        case .biometryNotEnrolled:
            step = .notSetUp
            HandsOn.shared.hinder(.touchID, .unreadable(.notSetUp))
        case .biometryNotAvailable where context.biometryType == .none:
            step = .missing
            HandsOn.shared.hinder(.touchID, .notApplicable)
        case .biometryNotAvailable, .biometryLockout, .biometryDisconnected, .biometryNotPaired:
            step = .unavailable
            HandsOn.shared.hinder(.touchID, .unreadable(.missing))
        default:
            // Cancelled: nothing was learned.
            step = .ready
        }
    }
}

/// The list of replaced parts, which macOS shows to people and not to apps.
struct PartsTest: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array([words("Open System Settings › General › About."),
                           words("Look for “Parts & Service”. Without that heading nothing was replaced."),
                           words("Each part says what it is: “Genuine Apple Part” is good. “Unknown Part” is a problem, and so is “Used” when nobody told you.")].enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: "\(index + 1)").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.accentText).frame(width: 18)
                    Text(verbatim: step).font(.system(size: 14)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Button("Open System Settings") { openSystemSettings("com.apple.SystemProfiler.AboutExtension") }.sideButton().controlSize(.large).padding(.leading, 30)
        }
        .frame(maxWidth: 560).padding(20)
        .onAppear { HandsOn.shared.report(.partsAndService, isReady: true) }
    }
}
