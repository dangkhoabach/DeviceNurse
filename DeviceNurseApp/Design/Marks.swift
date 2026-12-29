import DeviceNurseCore
import SwiftUI

extension Verdict {
    var color: Color {
        switch self {
        case .good: Theme.good
        case .worthALook: Theme.warning
        case .problem: Theme.bad
        case .untested, .notApplicable: Theme.muted
        }
    }

    var symbol: String {
        switch self {
        case .good: "checkmark"
        case .worthALook: "exclamationmark"
        case .problem: "xmark"
        case .untested: "questionmark"
        case .notApplicable: "minus"
        }
    }
}

/// The seal of a verdict: a filled disc, hollow where nobody has looked. The sign inside says it without the colour.
struct Seal: View {
    let verdict: Verdict
    var size: CGFloat = 18

    var body: some View {
        let isHollow = verdict == .untested || verdict == .notApplicable
        ZStack {
            if isHollow {
                Circle().strokeBorder(verdict.color, style: StrokeStyle(lineWidth: 1.5, dash: verdict == .untested ? [3, 2] : []))
            } else {
                Circle().fill(verdict.color)
            }
            Image(systemName: verdict.symbol).font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(isHollow ? verdict.color : Theme.onSeal)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: Wording.name(verdict)))
        .accessibilityAddTraits(.isStaticText)
    }
}

/// The seal in front of a line, or a dot for one that is only there to be known.
struct LineMark: View {
    let verdict: Verdict?

    var body: some View {
        if let verdict { Seal(verdict: verdict) } else { Circle().fill(Theme.muted).frame(width: 5, height: 5).frame(width: 18).accessibilityHidden(true) }
    }
}

/// One mark for every check. Good stays low, trouble stands up, what nobody has tested is hollow.
struct MarkStrip: View {
    let board: Board
    let choose: (CheckGroup) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // A group without anything to judge has no marks to show.
            let groups = Navigation.groups.filter { !board.marks($0).isEmpty }
            ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                if index > 0 { Spacer(minLength: 0) }
                column(group)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: board)
    }

    private func column(_ group: CheckGroup) -> some View {
        let marks = board.marks(group), verdict = board.verdict(group)
        let standsOut = verdict == .problem || verdict == .worthALook
        return Button { choose(group) } label: {
            VStack(spacing: 7) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(Array(marks.enumerated()), id: \.offset) { Mark(verdict: $1) }
                }
                .frame(height: 36, alignment: .bottom)
                Text(verbatim: Wording.name(group)).font(.system(size: 11.5, weight: standsOut ? .semibold : .regular))
                    .foregroundStyle(standsOut ? Theme.text : Theme.muted).lineLimit(1).fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Wording.name(group)))
        .accessibilityValue(Text(verbatim: Wording.summary(of: marks)))
    }

    private struct Mark: View {
        let verdict: Verdict

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 3.5)
            Group { if verdict == .untested { shape.strokeBorder(Theme.muted, lineWidth: 1.5) } else { shape.fill(verdict.color) } }
                .frame(width: 7, height: verdict == .problem ? 36 : verdict == .worthALook ? 25 : 15)
        }
    }
}

/// A figure held against its limit: the notch is the limit, and the words below say whose it is.
struct LimitScale: View {
    let value: Double
    let limit: Double
    var top: Double = 100
    let verdict: Verdict
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { space in
                let width = space.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track).frame(height: 9)
                    Capsule().fill(verdict.color).frame(width: max(9, width * min(1, value / top)), height: 9)
                    Capsule().fill(Theme.text).frame(width: 2, height: 17).offset(x: width * min(1, limit / top) - 1)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 17)
            .accessibilityHidden(true)
            Text(verbatim: note).font(.system(size: 11.5)).foregroundStyle(Theme.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }
}
