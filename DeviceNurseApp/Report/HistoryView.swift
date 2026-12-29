import DeviceNurseCore
import SwiftUI

/// The checks that are kept, and what changed between two of them.
struct HistoryView: View {
    private let history = History.shared
    @State private var chosenOld: Date?
    @State private var chosenNew: Date?

    private var newer: CheckRecord? { history.records.first { $0.date == chosenNew } ?? history.records.first }
    /// Without a choice the oldest: over the longest time there is the most to see.
    private var older: CheckRecord? { history.records.first { $0.date == chosenOld } ?? history.records.last }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let older, let newer, older.date < newer.date || chosenOld != nil {
                    comparison(older, newer)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nothing to compare yet").heading(23)
                        Text("Every check is kept here. After the next one you can see what has changed.").font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                    }
                }
                if !history.records.isEmpty { list }
            }
            .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 22).frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await history.load() }
    }

    @ViewBuilder
    private func comparison(_ old: CheckRecord, _ new: CheckRecord) -> some View {
        let comparison = Comparison(from: old, to: new, purpose: Preferences.shared.purpose)
        // 78.42 and 78.44 percent are two numbers, but the same words.
        let changes = comparison.changes.filter { Wording.value($0.before) != Wording.value($0.after) }, worse = changes.filter(\.isWorse).count
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: !comparison.isSameMac ? words("These are two different Macs") : changes.isEmpty ? words("Nothing has changed")
                    : worse > 0 ? words("\(worse) things got worse") : words("Things changed, and nothing got worse")).heading(23)
                Text(verbatim: comparison.onlyOnce.isEmpty ? words("What changes every minute, such as the charge or the temperature, is left out.")
                    : words("\(comparison.onlyOnce.count) checks were done only once and can’t be compared.")).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                picker("From", $chosenOld, old.date)
                Image(systemName: "arrow.right").foregroundStyle(Theme.muted).accessibilityHidden(true)
                picker("To", $chosenNew, new.date)
            }
        }
        if !changes.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(changes.enumerated()), id: \.element.id) { index, change in
                    if index > 0 { Theme.line.frame(height: 1) }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: Wording.name(change.id)).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text)
                            Text(verbatim: Wording.name(change.id.group)).font(.system(size: 12)).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        value(change.before, change.verdictBefore)
                        Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted).accessibilityHidden(true)
                        value(change.after, change.verdictAfter)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 9)
                    .background(change.isWorse ? Theme.warning.opacity(0.08) : .clear)
                    .accessibilityElement(children: .combine)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16)).card()
        }
    }

    private func value(_ line: Line, _ verdict: Verdict?) -> some View {
        HStack(spacing: 8) {
            LineMark(verdict: verdict)
            Text(verbatim: Wording.value(line)).font(.system(size: 13.5, weight: .semibold)).monospacedDigit().foregroundStyle(Theme.text).lineLimit(2)
        }
        .frame(width: 190, alignment: .leading)
    }

    private func picker(_ title: LocalizedStringKey, _ choice: Binding<Date?>, _ shown: Date) -> some View {
        Picker(title, selection: Binding(get: { shown }, set: { choice.wrappedValue = $0 })) {
            ForEach(history.records) { Text(verbatim: Wording.day($0.date)).tag($0.date) }
        }
        .labelsHidden().fixedSize().accessibilityLabel(Text(title))
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Every Check").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).padding(.horizontal, 18).padding(.vertical, 12).accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 0) {
                ForEach(history.records) { record in
                    Theme.line.frame(height: 1)
                    CheckRow(record: record)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16)).card()
    }
}

private struct CheckRow: View {
    let record: CheckRecord

    var body: some View {
        let board = record.board()
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: sentence(Wording.moment(record.date))).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text)
                Text(verbatim: facts(board)).font(.system(size: 12)).monospacedDigit().foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 8)
            HStack(spacing: 12) {
                ForEach([Verdict.problem, .worthALook, .good, .untested], id: \.self) { verdict in
                    HStack(spacing: 5) {
                        Seal(verdict: verdict, size: 14)
                        Text(verbatim: "\(board.count(verdict))").font(.system(size: 12.5, weight: .semibold)).monospacedDigit().foregroundStyle(Theme.text)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Button("Report") { Navigation.shared.page = .report(of: record.date) }.sideButton()
            Button { History.shared.delete(record) } label: { Image(systemName: "trash") }.buttonStyle(.borderless).foregroundStyle(Theme.muted)
                .help(Text("Move to the Trash")).accessibilityLabel(Text("Move to the Trash"))
        }
        .padding(.horizontal, 18).padding(.vertical, 9)
    }

    private func facts(_ board: Board) -> String {
        let battery = board.line(.batteryCapacity).flatMap { $0.hasValue ? "\(Wording.name(CheckGroup.battery)) \(Wording.value($0))" : nil }
        let drive = board.line(.driveWear).flatMap { $0.hasValue ? "\(Wording.name(CheckID.driveWear)) \(Wording.value($0))" : nil }
        let system = board.reading(.systemVersion)?.text.map { "macOS " + $0.prefix { $0 != " " } }
        return [battery, drive, system].compactMap(\.self).joined(separator: " · ")
    }

    /// Vietnamese puts a small word before the time, which begins the row here.
    private func sentence(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }
}
