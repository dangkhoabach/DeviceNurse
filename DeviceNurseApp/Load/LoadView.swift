import DeviceNurseCore
import SwiftUI

/// On every page while the Mac works hard: how long it will take, and the way out.
struct LoadStrip: View {
    private let load = LoadTest.shared, walk = HandsOn.shared

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "flame").foregroundStyle(Theme.accentText).accessibilityHidden(true)
            Text("This Mac works as hard as it can. Heat and loud fans are normal now.").foregroundStyle(Theme.text).lineLimit(1)
            Spacer(minLength: 8)
            let left = Duration.seconds(max(0, load.length.rawValue - (load.samples.last?.seconds ?? 0)))
            Text("\(left.formatted(.time(pattern: .minuteSecond))) left").monospacedDigit().foregroundStyle(Theme.secondaryText)
            Button("Stop") { load.stop() }.sideButton().controlSize(.small)
                // In the keyboard test Escape is a key like any other.
                .keyboardShortcut(walk.current == .keys ? nil : .cancelAction)
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 22).frame(height: 36)
        .background(Theme.selection)
        .accessibilityElement(children: .contain)
    }
}

/// Starts the work and shows it, second by second.
struct LoadCard: View {
    private let load = LoadTest.shared
    @State private var length = LoadTest.Length.short

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Processor and graphics").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    if let ending = load.ending {
                        let sentence = Wording.sentence(ending)
                        Finding(text: sentence.text, verdict: sentence.verdict)
                    }
                }
                Spacer(minLength: 12)
                if !load.isRunning {
                    Picker("How long", selection: $length) {
                        Text("2 Minutes").tag(LoadTest.Length.short)
                        Text("10 Minutes").tag(LoadTest.Length.long)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    MainButton(load.samples.isEmpty ? "Start" : "Start Again") { load.start(length) }.controlSize(.large).disabled(load.isBusy)
                }
            }
            if load.samples.isEmpty {
                Text("Every core gets work with a known answer, and halfway through the graphics join in. The Mac gets warm, its fans get loud and other apps get slow: that is meant to be. It stops by itself when it gets too hot, or when the battery is nearly empty.")
                    .font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            } else {
                LoadGraphs(samples: load.samples, length: load.length.rawValue)
            }
        }
        .padding(18)
        .card()
    }
}

/// The one test that writes a file: it says so before anybody starts it.
struct DriveCard: View {
    private let load = LoadTest.shared

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Drive").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text("Writes a file of 1 GB to this Mac, reads it back and compares every byte. The file is gone afterwards, also when you stop.")
                    .font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2)
                if let obstacle = load.driveObstacle { Finding(text: Wording.reasonText(obstacle)).padding(.top, 4) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            if let progress = load.driveProgress {
                ProgressView(value: progress).frame(width: 120).accessibilityLabel(Text("Drive"))
                Button("Stop") { load.stopDrive() }.sideButton().controlSize(.large)
            } else {
                Button("Write and Read 1 GB") { load.testDrive() }.sideButton().controlSize(.large).disabled(load.isBusy)
            }
        }
        .padding(18)
        .card()
    }
}
