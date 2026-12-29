import AppKit
import DeviceNurseCore
import SwiftUI

/// The Quick Check from its first page to the summary. The tests in between have pages of their own.
struct QuickView: View {
    private let quick = QuickCheck.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch quick.current {
                case nil: QuickIntro()
                case .reading: QuickReading()
                case .test(let id): QuickPause(id: id)
                case .working: QuickWork()
                case .done: QuickSummary()
                }
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // A new step begins at its top.
        .id(quick.current)
    }
}

/// How far the Quick Check has come, on every page, and the way back to it.
struct QuickStrip: View {
    private let quick = QuickCheck.shared, navigation = Navigation.shared

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 3) {
                ForEach(quick.steps.indices.dropLast(), id: \.self) { index in
                    Capsule().fill(index < quick.position ? Theme.accentText : index == quick.position ? Theme.accentText.opacity(0.5) : Theme.track).frame(height: 5)
                }
            }
            .frame(minWidth: 160, maxWidth: 420)
            .accessibilityElement().accessibilityLabel(Text("Quick Check")).accessibilityValue(Text("\(quick.position + 1) of \(quick.steps.count - 1)"))
            Spacer(minLength: 0)
            Stopwatch(start: quick.started)
            Text("of about 10 minutes").foregroundStyle(Theme.secondaryText)
            if navigation.page != .quick {
                Button("Go On") {
                    navigation.page = .quick
                    quick.resume()
                }
                .sideButton().controlSize(.small)
            }
        }
        .font(.system(size: 12.5)).lineLimit(1)
        .padding(.horizontal, 22).frame(height: 36)
        .background(Theme.selection)
        .accessibilityElement(children: .contain)
    }
}

private struct QuickTitle<Trailing: View>: View {
    let title: LocalizedStringKey
    let advice: LocalizedStringKey
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).heading(23)
                Text(advice).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 10) { trailing }.controlSize(.large)
        }
    }
}

private struct QuickIntro: View {
    private let quick = QuickCheck.shared

    private var parts: [(symbol: String, name: String, seconds: Int)] {
        let groups = CheckGroup.allCases.filter { group in QuickCheck.tests.contains { $0.group == group } }
        return [(Wording.symbol(.locks), words("Locks and identity"), QuickCheck.readingSeconds)]
            + groups.map { group in (Wording.symbol(group), Wording.name(group), QuickCheck.tests.filter { $0.group == group }.reduce(0) { $0 + Wording.seconds($1) }) }
            + [(Wording.symbol(.load), words("Hard work, and a look at the case"), QuickCheck.workingSeconds)]
    }

    var body: some View {
        QuickTitle(title: "Check a used Mac in about ten minutes", advice: "Step by step, before you pay. You can skip any step: what was skipped is never called good.") {
            MainButton("Start") { quick.start() }.keyboardShortcut(.defaultAction)
        }
        VStack(spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Theme.line.frame(height: 1) }
                HStack(spacing: 12) {
                    Image(systemName: part.symbol).foregroundStyle(Theme.accentText).frame(width: 24).accessibilityHidden(true)
                    Text(verbatim: part.name).fontWeight(.medium).foregroundStyle(Theme.text)
                    Spacer(minLength: 12)
                    Text(verbatim: Duration.seconds(part.seconds).formatted(.time(pattern: .minuteSecond))).monospacedDigit().foregroundStyle(Theme.muted)
                }
                .font(.system(size: 13.5)).padding(.horizontal, 18).frame(height: 40)
                .accessibilityElement(children: .combine)
            }
        }
        .card()
        VStack(alignment: .leading, spacing: 8) {
            hint("powerplug", "Have a charger or a USB disk ready for the ports, and headphones with a cable.")
            hint("speaker.wave.2", "Turn the sound up halfway, and close what is open on this Mac: at the end it has to work hard for two minutes.")
            hint("camera", "macOS asks whether the app may use the camera and the microphone. Nothing of it is kept.")
        }
        .padding(.horizontal, 18)
        Button("This Mac Is Not Set Up Yet…") { Navigation.shared.sheet = .notSetUp }.sideButton()
    }

    private func hint(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Theme.muted).frame(width: 24).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.secondaryText).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13))
    }
}

/// What the Mac says by itself, beside what only a person can compare.
private struct QuickReading: View {
    private let quick = QuickCheck.shared, checkup = Checkup.shared

    var body: some View {
        let board = checkup.board
        QuickTitle(title: "Is this the Mac you were promised?", advice: "Compare the serial number with the one on the bottom of the case and on the box, and the rest with what the seller wrote.") {
            MainButton("Next") { quick.proceed() }.keyboardShortcut(.defaultAction).disabled(checkup.isReading)
        }
        LocksCard(board: board)
        VStack(spacing: 0) {
            ForEach([CheckID.serialNumber, .modelName, .partNumber, .chip, .memory, .driveSize, .batteryCapacity, .batteryCycles], id: \.self) { id in
                if id != .serialNumber { Theme.line.frame(height: 1) }
                HStack(spacing: 12) {
                    Text(verbatim: id.group == .battery ? "\(Wording.name(.battery)): \(Wording.name(id))" : id == .driveSize ? Wording.name(.storage) : Wording.name(id)).foregroundStyle(Theme.secondaryText)
                    Spacer(minLength: 12)
                    if let line = board.line(id) {
                        Text(verbatim: Wording.value(line)).fontWeight(.semibold).foregroundStyle(Theme.text).textSelection(.enabled)
                            .font(.system(size: id == .serialNumber ? 17 : 13.5, design: id == .serialNumber ? .monospaced : .default))
                    } else {
                        SkeletonBlock(width: 120, height: 12).skeleton()
                    }
                }
                .font(.system(size: 13.5)).padding(.horizontal, 18).frame(minHeight: 40)
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }
}

private struct QuickPause: View {
    let id: CheckID
    private let quick = QuickCheck.shared

    var body: some View {
        QuickTitle(title: "The Quick Check is paused", advice: "What you answered so far is kept.") {
            Button("To the Summary") { quick.skipToSummary() }.sideButton()
            MainButton("Go On") { quick.resume() }.keyboardShortcut(.defaultAction)
        }
        HStack(spacing: 12) {
            Image(systemName: Wording.symbol(id.group)).foregroundStyle(Theme.accentText).frame(width: 24).accessibilityHidden(true)
            Text(verbatim: words("Next: \(Wording.name(id))")).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text)
            Spacer(minLength: 0)
        }
        .padding(18).card()
    }
}

/// Two minutes of hard work, and what eyes can find meanwhile.
private struct QuickWork: View {
    private let quick = QuickCheck.shared, checkup = Checkup.shared, load = LoadTest.shared

    var body: some View {
        let board = checkup.board
        QuickTitle(title: "Let it work, and look at the case", advice: "Some faults only show when a Mac is hot. The two minutes are enough to look at it from all sides.") {
            // The work would go on behind the summary.
            MainButton("To the Summary") { quick.proceed() }.disabled(load.isRunning)
        }
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Hard work").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                if let ending = load.ending {
                    let sentence = Wording.sentence(ending)
                    Finding(text: sentence.text, verdict: sentence.verdict)
                } else {
                    Text("Every core and the graphics calculate things with known answers. The Mac gets warm and loud. Save what is open in other apps first.")
                        .font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            if load.isRunning {
                ProgressView(value: min(1, (load.samples.last?.seconds ?? 0) / load.length.rawValue)).frame(width: 160).accessibilityLabel(Text("Hard work"))
            } else {
                Button(load.ending == nil ? "Work for 2 Minutes" : "Start Again") { load.start(.short) }.sideButton().controlSize(.large).disabled(load.isBusy)
            }
        }
        .padding(18).card()
        VStack(spacing: 0) {
            ForEach(QuickCheck.looks.filter { board.reading($0) != .notApplicable }, id: \.self) { id in
                if id != QuickCheck.looks.first { Theme.line.frame(height: 1) }
                HStack(alignment: .center, spacing: 14) {
                    LineMark(verdict: board.judgement(id)?.verdict)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: Wording.name(id)).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text)
                        Text(verbatim: Wording.task(id).advice).font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 12)
                    Picker(Wording.name(id), selection: Binding(get: { board.reading(id)?.flag }, set: { if let isFine = $0 { checkup.keep([Line(id, .flag(isFine), source: .person)], for: id) } })) {
                        Text(verbatim: Wording.name(Verdict.good)).tag(Bool?.some(true))
                        Text(verbatim: Wording.name(Verdict.worthALook)).tag(Bool?.some(false))
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                .padding(.horizontal, 18).padding(.vertical, 11)
            }
        }
        .card()
    }
}

private struct QuickSummary: View {
    private let quick = QuickCheck.shared, checkup = Checkup.shared, navigation = Navigation.shared
    @State private var isCopied = false

    var body: some View {
        let board = checkup.board
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: Wording.headline(board, isReading: false)).heading(23)
                Legend(board: board)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button(isCopied ? "Copied" : "Copy Summary") { copy() }.sideButton().help(Text("A few lines of plain text for a message."))
                MainButton("Save Report…") { navigation.page = .report(of: nil) }
            }
            .controlSize(.large).disabled(checkup.isReading)
        }
        MarkStrip(board: board) { navigation.page = .group($0) }
        let lines = CheckGroup.allCases.flatMap { board.groups[$0] ?? [] }
        let notInOrder = [Verdict.problem, .worthALook].flatMap { verdict in lines.filter { board.judgement($0.id)?.verdict == verdict } }
        if !notInOrder.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(notInOrder.enumerated()), id: \.element.id) { index, line in
                    if index > 0 { Theme.line.frame(height: 1) }
                    Button { navigation.open.insert(line.id); navigation.page = .group(line.id.group) } label: {
                        HStack(spacing: 12) {
                            LineMark(verdict: board.judgement(line.id)?.verdict)
                            Text(verbatim: "\(Wording.name(line.id.group)): \(Wording.name(line.id))").fontWeight(.medium).foregroundStyle(Theme.text)
                            Spacer(minLength: 12)
                            Text(verbatim: Wording.value(line)).fontWeight(.semibold).foregroundStyle(Theme.text)
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted).accessibilityHidden(true)
                        }
                        .font(.system(size: 13.5)).padding(.horizontal, 18).frame(minHeight: 42).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
        let open = lines.filter { Rules.isJudged($0.id) && board.judgement($0.id)?.verdict == .untested }
        if !open.isEmpty {
            Text(verbatim: words("Still unknown: \(open.map { Wording.name($0.id) }.joined(separator: ", ")).")).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        VStack(alignment: .leading, spacing: 14) {
            point("person.badge.shield.checkmark", "Only Apple’s servers know for certain who this Mac belongs to. Let the seller erase it and set it up with you before you pay.") {
                Button("How to Be Sure…") { navigation.sheet = .certainty }.sideButton()
            }
            point("camera", "The app can’t give back its permission for the camera and the microphone. On a Mac that is not yours, switch it off in Privacy & Security.") {
                Button("Open Settings") { openSystemSettings("com.apple.preference.security?Privacy_Camera") }.sideButton()
            }
        }
        .padding(18).card()
        HStack {
            if let duration = quick.duration { Text(verbatim: words("Done in \(Duration.seconds(duration).formatted(.time(pattern: .minuteSecond)))")).font(.system(size: 12.5)).foregroundStyle(Theme.muted) }
            Spacer()
            Button("Close the Quick Check") { quick.close(); navigation.page = .overview }.sideButton()
        }
    }

    private func point(_ symbol: String, _ text: LocalizedStringKey, @ViewBuilder button: () -> some View) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(Theme.accentText).frame(width: 24).accessibilityHidden(true)
            Text(text).font(.system(size: 13)).foregroundStyle(Theme.text).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            button()
        }
    }

    private func copy() {
        guard let record = checkup.record else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Wording.report(record.masked(), in: AppLocale.selected).summary, forType: .string)
        isCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}
