import DeviceNurseCore
import SwiftUI

/// The sidebar and the page chosen in it.
struct ContentView: View {
    @Bindable private var navigation = Navigation.shared
    private let checkup = Checkup.shared, walk = HandsOn.shared, load = LoadTest.shared, quick = QuickCheck.shared

    var body: some View {
        NavigationSplitView {
            Sidebar().navigationSplitViewColumnWidth(min: 200, ideal: 216, max: 280)
        } detail: {
            VStack(spacing: 0) {
                if Installation.isPortable { PortableStrip() }
                if load.isRunning { LoadStrip() }
                if quick.isOpen { QuickStrip() }
                ZStack {
                    if let test = walk.current {
                        HandsOnView(id: test).id(test)
                    } else {
                        switch navigation.page {
                        case .overview: OverviewView()
                        case .quick: QuickView()
                        case .group(let group): GroupView(group: group).id(group)
                        case .report(let date): ReportView(date: date).id(date)
                        case .history: HistoryView()
                        case .settings: SettingsView()
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // The title bar is clear: without this, what scrolls under it runs through the title.
            .overlay(alignment: .top) { Color.clear.frame(height: 0).background(Theme.window, ignoresSafeAreaEdges: .top) }
            .background(Theme.window)
            .toolbarBackground(.hidden, for: .windowToolbar)
            .toolbar {
                PlainToolbarItem(placement: .navigation) { Text(verbatim: title).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.text).padding(.leading, 6) }
                ToolbarGap()
                // Always there: a button that comes and goes makes AppKit lay out the whole bar again.
                ToolbarItem(placement: .primaryAction) {
                    Button("Save Report…") { navigation.page = .report(of: nil) }.disabled(isInReport || walk.current != nil)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { checkup.read() } label: {
                        ZStack {
                            Image(systemName: "arrow.clockwise").opacity(checkup.isReading ? 0 : 1)
                            if checkup.isReading { ProgressView().controlSize(.small) }
                        }
                    }
                    .disabled(checkup.isReading)
                    .help(Text("Read Again"))
                    .accessibilityLabel(Text("Read Again"))
                }
            }
        }
        .frame(minWidth: 980, minHeight: 680)
        .background(WindowSetup())
        .sheet(item: $navigation.sheet) { StepsSheet(kind: $0).environment(\.locale, AppLocale.selected.locale) }
        .alert(words("Did this Mac switch itself off?"), isPresented: .constant(load.wasCutShort)) {
            Button(words("Yes, by Itself")) { load.explain(switchedItselfOff: true) }
            Button(words("No"), role: .cancel) { load.explain(switchedItselfOff: false) }
        } message: {
            Text(verbatim: words("The last test under load was cut short, and the Mac has been started again since."))
        }
        .task { if checkup.duration == nil { checkup.read() } }
        // Another page chosen in the sidebar ends the walk.
        .onChange(of: navigation.page) { if navigation.page != .quick || !quick.isOpen { walk.stop() } }
    }

    private var isInReport: Bool { if case .report = navigation.page { true } else { false } }

    private var title: String {
        if walk.current != nil, !quick.isOpen { return words("Try It Yourself") }
        return switch navigation.page {
        case .overview: words("Overview")
        case .quick: words("Quick Check")
        case .group(let group): Wording.name(group)
        case .report: words("Report")
        case .history: words("Earlier Checks")
        case .settings: words("Settings")
        }
    }
}

private struct PortableStrip: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "externaldrive").foregroundStyle(Theme.accentText).accessibilityHidden(true)
            Text("Running without being installed: nothing is kept on this Mac.").foregroundStyle(Theme.text).lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 22).frame(height: 30)
        .background(Theme.selection)
    }
}

private struct Sidebar: View {
    @Bindable private var navigation = Navigation.shared
    private let checkup = Checkup.shared, history = History.shared

    var body: some View {
        let board = checkup.board
        List(selection: Binding(get: { navigation.page }, set: { if let page = $0 { navigation.page = page } })) {
            row(.overview, words("Overview"), "list.bullet.clipboard", nil)
            row(.quick, words("Quick Check"), "stopwatch", nil)
            Section {
                ForEach(Navigation.groups, id: \.self) { group in
                    row(.group(group), Wording.name(group), Wording.symbol(group), board.verdict(group))
                }
            } header: { Text("Part by part").foregroundStyle(Theme.muted) }
            Section {
                row(.report(of: nil), words("Report"), "doc.text", nil)
                if history.keepsChecks { row(.history, words("Earlier Checks"), "clock.arrow.circlepath", nil) }
            } header: { Text("Results").foregroundStyle(Theme.muted) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { SettingsRow(isSelected: navigation.page == .settings) { navigation.page = .settings } }
        .scrollContentBackground(.hidden)
        .background(Theme.sidebar)
    }

    private func row(_ page: Navigation.Page, _ title: String, _ symbol: String, _ verdict: Verdict?) -> some View {
        let isSelected = navigation.page == page
        return Label {
            HStack(spacing: 6) {
                Text(verbatim: title).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
                Spacer(minLength: 4)
                if let verdict { Seal(verdict: verdict, size: 14) }
            }
        } icon: { Image(systemName: symbol).foregroundStyle(isSelected ? Theme.accentText : Theme.muted) }
            .foregroundStyle(Theme.text)
            .tag(page)
            .background(SystemSelectionRemover())
            .listRowBackground(isSelected ? RoundedRectangle(cornerRadius: 10).fill(Theme.selection).padding(.horizontal, 10) : nil)
    }
}

/// The list still selects, by mouse and by keyboard; only the system's strong colour goes.
private struct SystemSelectionRemover: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        // Not in the list yet when it is made.
        DispatchQueue.main.async {
            var parent = view.superview
            while let current = parent, !(current is NSTableView) { parent = current.superview }
            (parent as? NSTableView)?.selectionHighlightStyle = .none
        }
    }
}

private struct SettingsRow: View {
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Button(action: action) {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape").font(.system(size: 16)).foregroundStyle(isSelected ? Theme.accentText : Theme.muted).frame(width: 22)
                    Text("Settings").lineLimit(1).fontWeight(isSelected ? .semibold : .regular)
                }
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8).frame(height: 32)
                .contentShape(Rectangle())
                .background(isSelected ? Theme.selection : isHovered ? Color.primary.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .padding(.horizontal, 10).padding(.vertical, 8)
        }
        .background(Theme.sidebar)
    }
}
