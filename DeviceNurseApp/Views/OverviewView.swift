import DeviceNurseCore
import SwiftUI

/// The answer in one sentence, a mark for every check, the locks, and the figures people ask for.
struct OverviewView: View {
    private let checkup = Checkup.shared, navigation = Navigation.shared

    var body: some View {
        let board = checkup.board
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    let headline = Text(verbatim: Wording.headline(board, isReading: checkup.isReading)).heading(23)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { headline.fixedSize(); Spacer(minLength: 0); Legend(board: board) }
                        VStack(alignment: .leading, spacing: 8) { headline; Legend(board: board) }
                    }
                    about(board)
                }
                MarkStrip(board: board) { navigation.page = .group($0) }
                LocksCard(board: board)
                let tiles = [CheckGroup.battery, .storage, .sensors, .connections].filter { $0 != .battery || board.verdict($0) != .notApplicable }
                ViewThatFits(in: .horizontal) {
                    row(tiles, board)
                    VStack(spacing: 14) { row(Array(tiles.prefix(2)), board); row(Array(tiles.dropFirst(2)), board) }
                }
                let open = board.toTry
                if !open.isEmpty { ToTryCard(tests: open, title: words("\(open.count) checks need your eyes, ears and hands"), advice: words("They take about \(Wording.minutes(open)) minutes. You can skip any of them."), offersQuickCheck: true) }
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 22)
        }
    }

    private func row(_ groups: [CheckGroup], _ board: Board) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(groups, id: \.self) { Tile(group: $0, board: board).frame(minWidth: 212) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func about(_ board: Board) -> some View {
        HStack(spacing: 5) {
            let facts = facts(board)
            if !facts.isEmpty { Text(verbatim: facts + " ·").lineLimit(1) }
            Button { navigation.page = .settings } label: {
                Text(board.purpose == .buying ? "judged for a buyer" : "judged for the owner").foregroundStyle(Theme.accentText)
            }
            .buttonStyle(.plain)
            .help(Text("Change it in Settings"))
        }
        .font(.system(size: 12.5)).foregroundStyle(Theme.muted)
    }

    private func facts(_ board: Board) -> String {
        let facts = [CheckID.modelName, .memory].compactMap { id in board.line(id).flatMap { $0.reading.text ?? ($0.reading.number == nil ? nil : Wording.value($0)) } }
        let system = board.reading(.systemVersion)?.text.map { "macOS " + $0.prefix { $0 != " " } }
        let time = checkup.isReading ? nil : checkup.duration.map { words("read in \(Wording.seconds($0))") }
        return (facts + [system, time].compactMap(\.self)).joined(separator: " · ")
    }
}

struct Legend: View {
    let board: Board

    var body: some View {
        HStack(spacing: 16) {
            ForEach([Verdict.problem, .worthALook, .good, .untested], id: \.self) { verdict in
                HStack(spacing: 6) {
                    Seal(verdict: verdict, size: 16).accessibilityHidden(true)
                    Text(verbatim: "\(board.count(verdict))").fontWeight(.semibold).foregroundStyle(Theme.text).monospacedDigit()
                    Text(verbatim: Wording.name(verdict)).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: 12.5)).lineLimit(1).fixedSize()
    }
}

/// What the Mac can't find out alone, and the way to it.
struct ToTryCard: View {
    let tests: [CheckID]
    let title: String
    let advice: String
    var offersQuickCheck = false

    var body: some View {
        HStack(spacing: 14) {
            Seal(verdict: .untested, size: 22).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text)
                Text(verbatim: advice).font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            HStack(spacing: 10) {
                if !offersQuickCheck {
                    MainButton("Start") { HandsOn.shared.start(tests) }
                } else if Preferences.shared.purpose == .buying {
                    Button("All of Them") { HandsOn.shared.start(tests) }.sideButton()
                    MainButton("Quick Check, 10 Minutes") { Navigation.shared.page = .quick }
                } else {
                    Button("Quick Check, 10 Minutes") { Navigation.shared.page = .quick }.sideButton()
                    MainButton("All of Them") { HandsOn.shared.start(tests) }
                }
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.strongLine, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .accessibilityElement(children: .contain)
    }
}

/// The locks come first and largest: they alone can make a Mac worthless.
struct LocksCard: View {
    let board: Board
    private let navigation = Navigation.shared

    var body: some View {
        let verdict = board.verdict(.locks), isRead = board.groups[.locks] != nil
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 9) {
                CardTitle(group: .locks, verdict: verdict)
                if isRead {
                    let headline = Wording.headline(.locks, board)
                    Text(verbatim: headline.title).heading(19).fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: headline.advice).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    LockHelp(board: board).padding(.top, 2)
                } else {
                    VStack(alignment: .leading, spacing: 11) { SkeletonBlock(width: 260, height: 20); SkeletonBlock(height: 11); SkeletonBlock(width: 220, height: 11) }.skeleton()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                ForEach([CheckID.activationLock, .mdmEnrollment, .automatedEnrollment, .otherProfiles], id: \.self) { id in
                    if let line = board.line(id) {
                        HStack(spacing: 9) {
                            LineMark(verdict: board.judgement(id)?.verdict)
                            Text(verbatim: Wording.name(id)).foregroundStyle(Theme.secondaryText).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(verbatim: Wording.value(line)).fontWeight(.semibold).foregroundStyle(Theme.text).lineLimit(1).layoutPriority(1)
                        }
                        .font(.system(size: 13)).frame(height: 29).accessibilityElement(children: .combine)
                    }
                }
                if !isRead { VStack(spacing: 17) { ForEach(0..<4, id: \.self) { _ in SkeletonBlock(height: 12) } }.padding(.top, 8).skeleton() }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
        }
        .padding(18)
        .card(border: verdict == .problem ? Theme.bad : Theme.line, width: verdict == .problem ? 1.5 : 1)
    }
}

/// What to do about the locks: for the seller, or to be certain.
struct LockHelp: View {
    let board: Board
    private let navigation = Navigation.shared

    var body: some View {
        if board.purpose == .buying {
            HStack(spacing: 10) {
                if board.judgement(.activationLock)?.verdict == .problem {
                    Button("Show the Seller How…") { navigation.sheet = .seller }.sideButton()
                }
                Button("How to Be Sure…") { navigation.sheet = .certainty }.sideButton()
            }
        }
    }
}

struct CardTitle: View {
    let group: CheckGroup
    let verdict: Verdict?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: Wording.symbol(group)).foregroundStyle(Theme.muted).frame(width: 18).accessibilityHidden(true)
            Text(verbatim: Wording.name(group)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
            if group != .locks { Spacer(minLength: 0) }
            if let verdict { Seal(verdict: verdict, size: 17) }
        }
    }
}

/// One group in one figure. Opens its page.
private struct Tile: View {
    let group: CheckGroup
    let board: Board
    @State private var isHovered = false

    var body: some View {
        Button { Navigation.shared.page = .group(group) } label: {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(group: group, verdict: board.verdict(group))
                if board.groups[group] == nil {
                    VStack(alignment: .leading, spacing: 11) { SkeletonBlock(width: 96, height: 22); SkeletonBlock(height: 9); SkeletonBlock(width: 140, height: 9) }.padding(.top, 4).skeleton()
                } else {
                    content
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 134, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(border: isHovered ? Theme.strongLine : Theme.line)
        .onHover { isHovered = $0 }
    }

    @ViewBuilder
    private var content: some View {
        switch group {
        case .battery:
            figure(.batteryCapacity, beside: number(.batteryCycles).map { words("\(Int($0)) cycles") })
            if let value = number(.batteryCapacity) {
                scale(value, .batteryCapacity, words("Apple’s line: \(Wording.percent(Threshold.batteryCapacityWorthALook.value)) at the last cycle"))
            }
        case .storage:
            figure(.driveWear, beside: words("worn"))
            if let value = number(.driveWear) {
                scale(value, .driveWear, words("Worth a look from \(Wording.percent(Threshold.driveWearWorthALook.value))"))
            }
        case .sensors:
            figure(.hottestSensor, beside: number(.temperatureSensors).map { words("hottest of \(Wording.count($0))") })
            facts([.fanSpeed, .lidAngle])
        case .connections:
            figure(.wifiStandard, beside: nil, fallback: .wifi)
            facts([.wifiSignal, .wifiRate, .bluetooth])
        case .locks, .identity, .screen, .keyboard, .sound, .body, .incidents, .load:
            EmptyView()
        }
    }

    private func number(_ id: CheckID) -> Double? { board.reading(id)?.number }

    @ViewBuilder
    private func figure(_ id: CheckID, beside: String?, fallback: CheckID? = nil) -> some View {
        let isRead = board.line(id).map { if case .value = $0.reading { true } else { false } } ?? false
        if let line = board.line(isRead ? id : fallback ?? id) {
            // Without its brackets: "Wi-Fi 6 (802.11ax)" is too long here.
            let text = board.verdict(group) == .notApplicable ? words("Not on this Mac") : Wording.value(line).components(separatedBy: " (")[0]
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: text).font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
                if isRead, let beside { Text(verbatim: beside).font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Theme.muted) }
            }
            .lineLimit(1).minimumScaleFactor(0.75)
        }
    }

    private func scale(_ value: Double, _ id: CheckID, _ note: String) -> some View {
        LimitScale(value: value, limit: board.judgement(id)?.limit ?? 80, verdict: board.judgement(id)?.verdict ?? .good, note: note)
    }

    private func facts(_ ids: [CheckID]) -> some View {
        VStack(spacing: 5) {
            ForEach(ids, id: \.self) { id in
                if let line = board.line(id), line.reading != .notApplicable {
                    HStack(spacing: 0) {
                        Text(verbatim: Wording.name(id)).foregroundStyle(Theme.muted)
                        Spacer(minLength: 8)
                        Text(verbatim: Wording.value(line)).fontWeight(.medium).foregroundStyle(Theme.text).monospacedDigit()
                    }
                    .font(.system(size: 12.5)).lineLimit(1)
                }
            }
        }
    }
}
