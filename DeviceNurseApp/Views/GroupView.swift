import DeviceNurseCore
import SwiftUI

/// One part of the Mac: what the answer is, and every line it rests on.
struct GroupView: View {
    let group: CheckGroup
    private let checkup = Checkup.shared, load = LoadTest.shared

    var body: some View {
        let board = checkup.board
        ScrollView {
            if board.groups[group] != nil { page(board) } else { waiting }
        }
    }

    private func page(_ board: Board) -> some View {
        let headline = group == .load && load.isRunning ? Wording.working : Wording.headline(group, board), verdict = board.verdict(group)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                if let verdict { Seal(verdict: verdict, size: 34) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: headline.title).heading(21)
                    Text(verbatim: headline.advice).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if group == .locks { LockHelp(board: board) }
            if group == .battery { BatteryFigures(board: board) }
            if group == .load { LoadCard(); DriveCard() }
            let open = board.toTry.filter { $0.group == group }
            if !open.isEmpty { ToTryCard(tests: open, title: words("This part needs your eyes, ears or hands"), advice: Wording.effort(open) + ".") }
            // Without a battery there is nothing to list: every line would say so again.
            if verdict != .notApplicable || group != .battery {
                ForEach(Wording.sections(group).filter { $0.ids.contains { board.line($0) != nil } }, id: \.title) { LineTable(title: $0.title, ids: $0.ids, board: board) }
            }
            if group == .incidents { IncidentTimeline() }
        }
        .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var waiting: some View {
        VStack(alignment: .leading, spacing: 20) {
            SkeletonBlock(width: 300, height: 24)
            ForEach(0..<8, id: \.self) { _ in SkeletonBlock(height: 16) }
        }
        .padding(22).skeleton()
    }
}

private struct BatteryFigures: View {
    let board: Board

    var body: some View {
        if let capacity = board.reading(.batteryCapacity)?.number, let cycles = board.reading(.batteryCycles)?.number {
            HStack(alignment: .top, spacing: 14) {
                card(words("Holds, of what it held when new"), .batteryCapacity, capacity, top: 100, words("Apple’s line: \(Wording.percent(Threshold.batteryCapacityWorthALook.value)) at the last cycle"))
                let limit = board.judgement(.batteryCycles)?.limit ?? Threshold.batteryDesignCycles.value
                card(words("Charge cycles"), .batteryCycles, cycles, top: max(limit * 1.25, cycles), words("Made for \(Wording.count(limit))"))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func card(_ title: String, _ id: CheckID, _ value: Double, top: Double, _ note: String) -> some View {
        let judgement = board.judgement(id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.muted).lineLimit(1)
                Spacer(minLength: 8)
                if let verdict = judgement?.verdict { Seal(verdict: verdict, size: 17) }
            }
            if let line = board.line(id) { Text(verbatim: Wording.value(line)).font(.system(size: 32, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text) }
            LimitScale(value: value, limit: judgement?.limit ?? top, top: top, verdict: judgement?.verdict ?? .good, note: note)
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }
}

/// Lines under a title. Each opens to say what it means, where it was read and what it was held against.
private struct LineTable: View {
    let title: String
    let ids: [CheckID]
    let board: Board
    private let navigation = Navigation.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).padding(.horizontal, 18).padding(.vertical, 12).accessibilityAddTraits(.isHeader)
            ForEach(ids, id: \.self) { id in
                if let line = board.line(id) {
                    Theme.line.frame(height: 1)
                    LineRow(line: line, board: board, hasTests: ids.contains(where: \.isHandsOn), isOpen: navigation.open.contains(id)) { navigation.open.formSymmetricDifference([id]) }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .card()
    }
}

private struct LineRow: View {
    let line: Line
    let board: Board
    /// Room for a button at the end, so that the values of a table stand under each other.
    let hasTests: Bool
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: toggle) {
                    HStack(spacing: 12) {
                        LineMark(verdict: board.judgement(line.id)?.verdict)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: Wording.name(line.id)).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text)
                            if let note = Wording.note(line) { Text(verbatim: note).font(.system(size: 12.5)).foregroundStyle(Theme.muted) }
                        }
                        Spacer(minLength: 12)
                        Text(verbatim: Wording.value(line)).font(.system(size: 13.5, weight: .semibold)).monospacedDigit().multilineTextAlignment(.trailing)
                            .foregroundStyle(isMissing ? Theme.muted : Theme.text)
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted).rotationEffect(.degrees(isOpen ? 90 : 0)).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text(isOpen ? "Hides what it means" : "Shows what it means"))
                if hasTests {
                    ZStack(alignment: .trailing) {
                        Color.clear
                        if line.id.isHandsOn, line.reading != .notApplicable {
                            Button(isMissing ? "Try" : "Try Again") { HandsOn.shared.start([line.id]) }.sideButton()
                                .accessibilityLabel(Text(verbatim: words("Try") + ", " + Wording.name(line.id)))
                        }
                    }
                    .frame(width: 84, height: 30).padding(.trailing, 16)
                }
            }
            if isOpen {
                details
                if asksApple { Button("How to Be Sure…") { Navigation.shared.sheet = .certainty }.sideButton().padding(.leading, 48).padding(.bottom, 15) }
            }
        }
        .background(isOpen ? Theme.selection.opacity(0.45) : .clear, in: Rectangle())
    }

    /// "No sign" is not an answer to stop at: there is a way to get one.
    private var asksApple: Bool { line.id == .automatedEnrollment && line.reading.flag != true && board.purpose == .buying }

    private var isMissing: Bool { if case .value = line.reading { false } else { true } }

    private var details: some View {
        HStack(alignment: .top, spacing: 26) {
            detail(words("What it means"), Text(verbatim: Wording.meaning(line.id)))
            if let yardstick = Wording.yardstick(line.id, board) { detail(words("What it is held against"), Text(verbatim: yardstick)) }
            detail(words("Where it was read"), line.id.origin.map { Text(verbatim: $0).font(.system(size: 11.5, design: .monospaced)) } ?? Text("By the eyes of whoever does the check"))
        }
        .padding(.leading, 48).padding(.trailing, 18).padding(.bottom, asksApple ? 10 : 15)
        .textSelection(.enabled)
    }

    private func detail(_ title: String, _ text: Text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Theme.muted)
            text.font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText).lineSpacing(1.5).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
