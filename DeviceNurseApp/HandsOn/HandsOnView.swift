import DeviceNurseCore
import SwiftUI

/// One test: what to do, the field it happens in, and three answers that never change their place.
struct HandsOnView: View {
    let id: CheckID
    @Bindable private var walk = HandsOn.shared
    private let quick = QuickCheck.shared

    var body: some View {
        // Takes the size the window gives. Text that asks for its full height here would stretch the whole window.
        GeometryReader { _ in
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: Wording.name(id.group) + (walk.queue.count > 1 ? " · " + words("\(walk.position + 1) of \(walk.queue.count)") : ""))
                            .font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                        Text(verbatim: Wording.task(id).title).heading(23)
                        Text(verbatim: Wording.task(id).advice).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    // The Quick Check has one clock for all of it.
                    if !quick.isOpen { Stopwatch(start: walk.started) }
                }
                field
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .card()
                answers
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 18)
        }
    }

    @ViewBuilder
    private var field: some View {
        switch id {
        case .screenSpots: PicturesTest(id: id, pictures: ScreenPicture.spots)
        case .screenEvenness: PicturesTest(id: id, pictures: ScreenPicture.evenness)
        case .screenSmoothness: SmoothnessTest()
        case .screenBrightnessKeys: BrightnessTest()
        case .keys: KeysTest()
        case .trackpad: TrackpadTest()
        case .touchID: TouchIDTest()
        case .speakers: SpeakersTest()
        case .microphone: MicrophoneTest()
        case .soundMeasurement: MeasurementTest()
        case .headphones: HeadphonesTest()
        case .camera: CameraTest()
        case .ports: PortsTest()
        case .lidMovement: LidTest()
        case .lightChange: LightTest()
        case .partsAndService: PartsTest()
        default: LookTest(id: id, symbol: id.group == .body ? "eye" : "light.max")
        }
    }

    /// The keyboard test needs every key for itself: there the answers are for the mouse only.
    private var hasShortcuts: Bool { id != .keys }

    private var answers: some View {
        HStack(spacing: 10) {
            Button(quick.isOpen ? "Pause" : "Stop") { walk.stop() }.sideButton().help(Text("Goes back. What you answered so far is kept."))
            Spacer(minLength: 12)
            Button { walk.answer(.skipped) } label: { label("Skip", "S") }
                .sideButton().keyboardShortcut(hasShortcuts ? KeyboardShortcut("s", modifiers: []) : nil)
            Button { walk.answer(.problem) } label: { label("Problem", "X") }
                .sideButton().keyboardShortcut(hasShortcuts ? KeyboardShortcut("x", modifiers: []) : nil)
            MainButton("Good") { walk.answer(.good) }
                .keyboardShortcut(hasShortcuts ? .defaultAction : nil)
                .disabled(!walk.isReady)
                .help(walk.isReady ? Text(verbatim: "") : Text("Waits until everything was tried."))
        }
        .controlSize(.large)
    }

    private func label(_ title: LocalizedStringKey, _ key: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
            if hasShortcuts { Text(verbatim: key).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(Theme.muted) }
        }
        .padding(.horizontal, 4)
    }
}

/// How long this test has taken. Only this small text is drawn again every second.
struct Stopwatch: View {
    let start: Date

    var body: some View {
        Text(timerInterval: start...start.addingTimeInterval(3_600), countsDown: false)
            .font(.system(size: 15, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(Theme.muted)
            .accessibilityHidden(true)
    }
}

/// What a test has noticed so far: a seal once it has seen enough, a hollow one before that.
struct Finding: View {
    let text: String
    var verdict = Verdict.untested

    var body: some View {
        HStack(spacing: 8) {
            Seal(verdict: verdict, size: 18)
            Text(verbatim: text).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Why a test can't go on, and what helps.
struct Obstacle: View {
    let symbol: String
    let title: String
    let advice: String
    var button: (title: LocalizedStringKey, action: () -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(Theme.muted).accessibilityHidden(true)
            Text(verbatim: title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
            Text(verbatim: advice).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).frame(maxWidth: 460)
            if let button { Button(button.title, action: button.action).sideButton().padding(.top, 4) }
        }
        .multilineTextAlignment(.center).padding(24)
    }
}

/// Only eyes can answer this one.
struct LookTest: View {
    let id: CheckID
    let symbol: String

    var body: some View {
        Image(systemName: symbol).font(.system(size: 72, weight: .light)).foregroundStyle(Theme.accentText).accessibilityHidden(true)
            .onAppear { HandsOn.shared.report(id, isReady: true) }
    }
}

/// Asks the Mac for a value again and again while a test is open, away from the main thread.
@MainActor
func watch<Value: Sendable>(every pause: Duration = .milliseconds(150), _ read: @escaping @Sendable () async -> Value, _ use: (Value) -> Void) async {
    while !Task.isCancelled {
        let value = await Task.detached(operation: read).value
        guard !Task.isCancelled else { return }
        use(value)
        try? await Task.sleep(for: pause)
    }
}

/// The page of System Settings with this address.
@MainActor
func openSystemSettings(_ pane: String) {
    if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
}
