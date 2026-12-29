import AppKit
import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

/// Day by day what went wrong, in plain words. Each opens to say what it means and what macOS wrote.
struct IncidentTimeline: View {
    private enum Shown: Hashable { case all, mac, apps }

    private let checkup = Checkup.shared
    @State private var log: IncidentLog?
    @State private var shown = Shown.all
    @State private var open: Set<URL> = []

    private var kinds: Set<Incident.Kind> {
        switch shown {
        case .all: Set(Incident.Kind.allCases)
        case .mac: [.panic, .restart]
        case .apps: [.crash, .hang]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("What happened, day by day").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                Picker("Show", selection: $shown) {
                    Text("Everything").tag(Shown.all)
                    Text("The Whole Mac").tag(Shown.mac)
                    Text("Apps").tag(Shown.apps)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            .padding(.horizontal, 18).padding(.vertical, 9)
            if let log { days(log) } else { SkeletonBlock(height: 120).skeleton().padding(18) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .card()
        .task(id: checkup.date) {
            log = await IncidentLog.current()
            #if DEBUG
            if Rehearsal.opensIncident, let first = log?.incidents.first { open = [first.id] }
            #endif
        }
    }

    @ViewBuilder
    private func days(_ log: IncidentLog) -> some View {
        if log.failure != nil, shown != .apps { remark(words("The reports about the whole Mac are missing here: only an administrator may read them.")) }
        let days = log.days(in: .current, kinds)
        if days.isEmpty { remark(words("macOS has no report about this.")) }
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(days, id: \.day) { day, events in
                Theme.line.frame(height: 1)
                Text(verbatim: Wording.day(day)).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted).padding(.horizontal, 18).padding(.top, 11).padding(.bottom, 3).accessibilityAddTraits(.isHeader)
                ForEach(events) { event in EventRow(event: event, isOpen: open.contains(event.id)) { open.formSymmetricDifference([event.id]) } }
            }
        }
    }

    private func remark(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Theme.line.frame(height: 1)
            Text(verbatim: text).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).padding(.horizontal, 18).padding(.vertical, 14)
        }
    }
}

private struct EventRow: View {
    let event: IncidentLog.Event
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 12) {
                    Image(systemName: Wording.symbol(event.latest.kind)).font(.system(size: 13, weight: .medium)).frame(width: 18)
                        .foregroundStyle(event.latest.app == nil ? Theme.warning : Theme.muted).accessibilityHidden(true)
                    Text(verbatim: Wording.sentence(event.latest)).font(.system(size: 13.5, weight: event.latest.app == nil ? .semibold : .regular)).foregroundStyle(Theme.text).lineLimit(2)
                    if event.incidents.count > 1 { Text("\(event.incidents.count) times").font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Theme.muted) }
                    Spacer(minLength: 12)
                    Text(verbatim: Wording.time(event.latest.date)).font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Theme.muted)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted).rotationEffect(.degrees(isOpen ? 90 : 0)).accessibilityHidden(true)
                }
                .padding(.horizontal, 18).padding(.vertical, 7).frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(isOpen ? "Hides what it means" : "Shows what it means"))
            if isOpen { EventDetails(incident: event.latest) }
        }
        .background(isOpen ? Theme.selection.opacity(0.45) : .clear, in: Rectangle())
    }
}

private struct EventDetails: View {
    let incident: Incident
    @State private var details: IncidentDetails?
    @State private var isRead = false

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if isRead {
                Text(verbatim: Wording.explanation(details?.cause)).font(.system(size: 13)).foregroundStyle(Theme.secondaryText).lineSpacing(1.5)
                if let excerpt = details?.excerpt, !excerpt.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What macOS wrote").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Theme.muted)
                        Text(verbatim: excerpt).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Theme.secondaryText)
                    }
                }
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([incident.file]) }.sideButton()
            } else {
                SkeletonBlock(height: 34).skeleton()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .padding(.leading, 48).padding(.trailing, 18).padding(.top, 2).padding(.bottom, 14)
        .task {
            details = await incident.details()
            isRead = true
        }
    }
}

extension IncidentLog {
    @MainActor static func current() async -> IncidentLog {
        #if DEBUG
        if let log = Rehearsal.incidents { return log }
        #endif
        return await IncidentsReader.read()
    }
}

extension Incident {
    @MainActor func details() async -> IncidentDetails? {
        #if DEBUG
        if let data = Rehearsal.report(of: self) { return IncidentDetails(kind, data) }
        #endif
        return await IncidentsReader.details(of: self)
    }
}
