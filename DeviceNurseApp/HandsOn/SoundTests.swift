import AVFoundation
import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

/// Asks for the camera or the microphone when its test begins, never before.
@MainActor
struct Permission {
    let kind: AVMediaType

    /// `nil` until somebody has answered.
    var isGiven: Bool? {
        #if DEBUG
        if let answer = Rehearsal.value("permission") { return answer == "given" }
        #endif
        return switch AVCaptureDevice.authorizationStatus(for: kind) {
        case .authorized: true
        case .notDetermined: nil
        default: false
        }
    }

    func ask() async -> Bool {
        if let isGiven { return isGiven }
        return await AVCaptureDevice.requestAccess(for: kind)
    }
}

/// macOS keeps the app from the camera or the microphone: says so, and where to change it.
struct NotAllowed: View {
    let id: CheckID
    let kind: AVMediaType

    var body: some View {
        Obstacle(symbol: kind == .video ? "video.slash" : "mic.slash",
                 title: kind == .video ? words("macOS keeps DeviceNurse from the camera") : words("macOS keeps DeviceNurse from the microphone"),
                 advice: words("Switch DeviceNurse on in System Settings › Privacy & Security, then come back. Or skip this step: it is kept as not tested."),
                 button: ("Open System Settings", { openSystemSettings("com.apple.preference.security?" + (kind == .video ? "Privacy_Camera" : "Privacy_Microphone")) }))
            .onAppear { HandsOn.shared.hinder(id, .unreadable(.notAllowed)) }
    }
}

/// Three buttons for three sounds, and which of them were heard.
private struct Sides: View {
    let device: SoundDevice?
    let heard: (Set<SoundPlayer.Side>) -> Void
    @State private var player = SoundPlayer()
    @State private var playing: SoundPlayer.Side?
    @State private var played: Set<SoundPlayer.Side> = []

    var body: some View {
        HStack(spacing: 16) {
            side(.left, words("Left"), "speaker.wave.2")
            side(.both, words("Both"), "speaker.wave.3")
            side(.right, words("Right"), "speaker.wave.2")
        }
        .onDisappear { Task { [player] in await player.stop() } }
    }

    private func side(_ side: SoundPlayer.Side, _ name: String, _ symbol: String) -> some View {
        Button { play(side) } label: {
            VStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(playing == side ? Theme.accentText : Theme.muted)
                    .symbolEffect(.variableColor.iterative, isActive: playing == side)
                    .scaleEffect(x: side == .left ? -1 : 1)
                HStack(spacing: 6) {
                    Text(verbatim: name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                    if played.contains(side) { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good) }
                }
            }
            .frame(width: 150, height: 104).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(playing == side ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(playing == side ? Theme.accentText : Theme.strongLine))
        .accessibilityAddTraits(played.contains(side) ? .isSelected : [])
    }

    private func play(_ side: SoundPlayer.Side) {
        playing = side
        Task {
            await player.sweep(side, on: device)
            // Another one may have been started in between.
            guard playing == side else { return }
            playing = nil
            played.insert(side)
            heard(played)
        }
    }
}

/// Nobody hears a speaker that is turned down.
private struct VolumeNote: View {
    let volume: Double?

    var body: some View {
        if let volume, volume < 0.3 {
            Finding(text: volume == 0 ? words("The sound is off. Turn it up with the keys first.") : words("The sound is low. Turn it up with the keys first."), verdict: .worthALook)
        }
    }
}

struct SpeakersTest: View {
    @State private var volume: Double?

    var body: some View {
        VStack(spacing: 20) {
            Sides(device: SoundDevice.first(.speakers)) { HandsOn.shared.report(.speakers, isReady: $0.isSuperset(of: [.left, .right])) }
            VolumeNote(volume: volume)
            Text("Each sound rises from a hum to a whistle in four seconds.").font(.system(size: 12.5)).foregroundStyle(Theme.muted)
        }
        .padding(20)
        .task { await watch(every: .milliseconds(400), { SoundDevice.first(.speakers)?.volume }) { volume = $0 } }
    }
}

struct HeadphonesTest: View {
    @State private var device: SoundDevice?

    var body: some View {
        VStack(spacing: 20) {
            if let device {
                Finding(text: words("Headphones are plugged in"), verdict: .good)
                Sides(device: device) { HandsOn.shared.report(.headphones, isReady: $0.isSuperset(of: [.left, .right])) }.id(device.id)
            } else {
                Image(systemName: "headphones").font(.system(size: 60, weight: .light)).foregroundStyle(Theme.accentText).accessibilityHidden(true)
                Finding(text: words("Waiting for headphones with a cable"))
            }
        }
        .padding(20)
        .task { await watch(every: .milliseconds(400), { SoundDevice.first(.headphones) }) { if $0 != device { device = $0 } } }
    }
}

struct MicrophoneTest: View {
    private enum Step { case asking, denied, ready, recording, playing, failed }
    private static let seconds = 3.0
    @State private var step = Step.asking
    @State private var level = 0.0
    @State private var loudest = 0.0
    @State private var recorder = SoundRecorder()
    @State private var work: Task<Void, Never>?
    @State private var player = SoundPlayer()

    var body: some View {
        Group {
            if step == .denied {
                NotAllowed(id: .microphone, kind: .audio)
            } else {
                VStack(spacing: 20) {
                    Image(systemName: step == .playing ? "speaker.wave.2" : "mic").font(.system(size: 44, weight: .light))
                        .foregroundStyle(step == .recording ? Theme.bad : Theme.accentText).accessibilityHidden(true)
                    RangeBar(value: level, range: 0...max(level, loudest)).frame(maxWidth: 420).accessibilityHidden(true)
                    switch step {
                    case .recording: Finding(text: words("Say something…"))
                    case .playing: Finding(text: words("This is what it heard"))
                    case .failed: Finding(text: SoundDevice.first(.microphone)?.volume == 0 ? words("The microphone is turned down in System Settings › Sound") : words("It gave no sound at all"), verdict: .worthALook)
                    default: Finding(text: loudest > 0 ? words("It heard you. Was the voice clear?") : words("Nothing recorded yet"), verdict: loudest > 0 ? .good : .untested)
                    }
                    Button(loudest > 0 ? "Record Again" : "Record 3 Seconds") { work = Task { await run() } }.sideButton().controlSize(.large).disabled(step != .ready && step != .failed)
                    Text("The recording stays in memory and is gone afterwards.").font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
        }
        .task { step = await Permission(kind: .audio).ask() ? .ready : .denied }
        .onDisappear { leave() }
    }

    /// Nobody listens any more: neither the microphone nor the speakers go on.
    private func leave() {
        work?.cancel()
        Task { [player] in await player.stop() }
    }

    private func run() async {
        step = .recording
        loudest = 0
        let meter = Task {
            while !Task.isCancelled {
                // Speech is far below full scale; the root makes it visible.
                level = Double(recorder.level.withLock { $0 }).squareRoot()
                loudest = max(loudest, level)
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        let recording = await recorder.record(seconds: Self.seconds)
        meter.cancel()
        level = 0
        guard !Task.isCancelled else { return }
        guard let recording, recording.samples.contains(where: { abs($0) > 1e-6 }) else {
            loudest = 0
            return step = .failed
        }
        step = .playing
        await player.play(left: recording.samples, right: recording.samples, rate: recording.rate, on: SoundDevice.first(.speakers))
        step = .ready
        HandsOn.shared.report(.microphone, isReady: true)
    }
}

struct MeasurementTest: View {
    private enum Step: Equatable { case asking, denied, ready, listening, done(SoundCheck.Finding) }
    @State private var step = Step.asking
    @State private var volume: Double?
    @State private var player = SoundPlayer()
    @State private var work: Task<Void, Never>?

    var body: some View {
        Group {
            if step == .denied {
                NotAllowed(id: .soundMeasurement, kind: .audio)
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "waveform").font(.system(size: 54, weight: .light)).foregroundStyle(Theme.accentText)
                        .symbolEffect(.variableColor.iterative, isActive: step == .listening).accessibilityHidden(true)
                    switch step {
                    case .listening: Finding(text: words("Listening… please be quiet"))
                    case .done(.microphoneSilent) where SoundDevice.first(.microphone)?.volume == 0:
                        Finding(text: words("The microphone is turned down in System Settings › Sound"), verdict: .worthALook)
                    case .done(let finding): Finding(text: Wording.name(finding), verdict: finding == .fine ? .good : finding == .unclear ? .untested : .problem)
                    default: Finding(text: words("Nothing measured yet"))
                    }
                    VolumeNote(volume: volume)
                    Button(step == .ready || step == .asking ? "Measure for \(Int(SoundCheck.duration.rounded(.up))) Seconds" : "Measure Again") { work = Task { await run() } }
                        .sideButton().controlSize(.large).disabled(step == .asking || step == .listening || volume == 0)
                }
                .padding(20)
            }
        }
        .task {
            step = await Permission(kind: .audio).ask() ? .ready : .denied
            await watch(every: .milliseconds(400), { SoundDevice.first(.speakers)?.volume }) { volume = $0 }
        }
        .onDisappear {
            work?.cancel()
            Task { [player] in await player.stop() }
        }
    }

    private func run() async {
        step = .listening
        HandsOn.shared.report(.soundMeasurement, isReady: false)
        let recorder = SoundRecorder()
        async let recording = recorder.record(seconds: SoundCheck.duration + 0.5)
        // The microphone first: its beginning is the silence everything is held against.
        try? await Task.sleep(for: .milliseconds(200))
        let (left, right) = await Task.detached { SoundCheck.signal(sampleRate: 48_000) }.value
        await player.play(left: left, right: right, on: SoundDevice.first(.speakers))
        let heard = await recording
        guard !Task.isCancelled else { return }
        let finding = await Task.detached { heard.map { SoundCheck.judge($0.samples, sampleRate: $0.rate) } ?? .unclear }.value
        step = .done(finding)
        HandsOn.shared.report(.soundMeasurement, isReady: finding == .fine, notes: [Line(.soundMeasured, .text(finding.rawValue))])
    }
}
