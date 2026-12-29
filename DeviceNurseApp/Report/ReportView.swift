import AppKit
import DeviceNurseCore
import SwiftUI
import UniformTypeIdentifiers

/// The report as it will be printed, and the ways to take it along.
struct ReportView: View {
    /// Of an earlier check, or of this one.
    let date: Date?
    private let checkup = Checkup.shared, history = History.shared, navigation = Navigation.shared
    @State private var language = AppLocale.selected
    @State private var showsSerial = false
    @State private var listsIncidents = Self.listsAtStart
    @State private var made: Made?
    @State private var isCopied = false

    private static var listsAtStart: Bool {
        #if DEBUG
        Rehearsal.opensIncident
        #else
        false
        #endif
    }

    /// What a report is made of. Another one is written as soon as something here changes.
    private struct Order: Equatable {
        var record: CheckRecord?
        var language: AppLocale
        var showsSerial: Bool
        var listsIncidents: Bool
    }

    private struct Made {
        let report: Report
        let pdf: Data
        let pages: [CGPDFPage]
        let fileName: String
    }

    private var record: CheckRecord? { date.map { date in history.records.first { $0.date == date } } ?? checkup.record }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: date.map { words("The check of \(Wording.day($0))") } ?? words("A report to keep or to pass on")).heading(23)
                        Text("Nothing is sent anywhere. It goes only where you put it.").font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                    }
                    Spacer(minLength: 0)
                    MainButton("Save PDF…") { made.map { save($0.pdf, $0.fileName, .pdf) } }.controlSize(.large)
                }
                OneOrTwoRows {
                    HStack(spacing: 10) { options }
                    HStack(spacing: 10) { ways }
                }
            }
            .padding(.horizontal, 22).padding(.top, 12)
            .disabled(made == nil)
            ScrollView {
                // Drawing a page takes a while: only those in sight.
                LazyVStack(spacing: 18) {
                    if let made {
                        ForEach(Array(made.pages.enumerated()), id: \.offset) { index, page in
                            PageView(page: page).aspectRatio(ReportPDF.page.width / ReportPDF.page.height, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.strongLine))
                                .accessibilityElement().accessibilityLabel(Text("Page \("\(index + 1)") of \("\(made.pages.count)")")).accessibilityValue(Text(verbatim: index == 0 ? made.report.summary : ""))
                        }
                    } else {
                        SkeletonBlock(height: 900).skeleton()
                    }
                }
                .frame(maxWidth: 760).padding(.horizontal, 22).padding(.bottom, 22).frame(maxWidth: .infinity)
            }
        }
        .task(id: Order(record: record, language: language, showsSerial: showsSerial, listsIncidents: listsIncidents)) { await make() }
    }

    @ViewBuilder
    private var options: some View {
        Picker("Language of the report", selection: $language) {
            Text(verbatim: "Tiếng Việt").tag(AppLocale.vi)
            Text(verbatim: "English").tag(AppLocale.en)
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
        // A kept check never had more than the end of it.
        if record?.isMasked == false {
            Toggle("Whole serial number", isOn: $showsSerial).toggleStyle(.checkbox).font(.system(size: 13))
                .help(Text("Without it the report shows only the last four characters, and can be posted in public."))
            Toggle("List every incident", isOn: $listsIncidents).toggleStyle(.checkbox).font(.system(size: 13))
                .help(Text("Day by day, with the names of the apps."))
        }
    }

    @ViewBuilder
    private var ways: some View {
        if date != nil { Button("Back to Earlier Checks") { navigation.page = .history }.sideButton() }
        Button(isCopied ? "Copied" : "Copy Summary") { copy() }.sideButton().help(Text("A few lines of plain text for a message."))
        Button("Save as Markdown…") { made.map { save(Data($0.report.markdown.utf8), $0.fileName, UTType(filenameExtension: "md") ?? .plainText) } }.sideButton()
        if let made {
            ShareLink(item: SharedReport(pdf: made.pdf, name: made.fileName), preview: SharePreview(made.fileName)) { Text("Share…") }.sideButton()
        }
    }

    private func make() async {
        guard let record else { return made = nil }
        let incidents = listsIncidents ? await IncidentLog.current() : nil
        let report = Wording.report(showsSerial ? record : record.masked(), in: language, incidents: incidents), fileName = report.fileName(on: record.date)
        let pdf = await Task.detached { ReportPDF.data(report) }.value
        guard !Task.isCancelled, let document = CGDataProvider(data: pdf as CFData).flatMap(CGPDFDocument.init) else { return }
        made = Made(report: report, pdf: pdf, pages: (1...max(1, document.numberOfPages)).compactMap(document.page), fileName: fileName)
    }

    private func copy() {
        guard let made else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(made.report.summary, forType: .string)
        isCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private func save(_ data: Data, _ name: String, _ type: UTType) {
        guard let window = WindowPresenter.window else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [type]
        panel.beginSheetModal(for: window) { answer in
            defer { Installation.forget() }
            guard answer == .OK, let url = panel.url else { return }
            do { try data.write(to: url, options: .atomic) } catch { NSAlert(error: error).beginSheetModal(for: window) }
        }
    }
}

/// Two groups at both ends of one row, or one below the other where that is too narrow. `ViewThatFits` would
/// build and measure every button twice, which made the page slow to open.
private struct OneOrTwoRows: Layout {
    private static let gap: CGFloat = 12, spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }, widest = sizes.map(\.width).max() ?? 0
        let row = Self.row(sizes), width = max(proposal.width ?? row, widest)
        return CGSize(width: width, height: row <= width ? sizes.map(\.height).max() ?? 0 : sizes.map(\.height).reduce(0, +) + Self.spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let first = subviews.first, let last = subviews.last else { return }
        let fits = Self.row(subviews.map { $0.sizeThatFits(.unspecified) }) <= bounds.width
        first.place(at: CGPoint(x: bounds.minX, y: fits ? bounds.midY : bounds.minY), anchor: fits ? .leading : .topLeading, proposal: .unspecified)
        last.place(at: CGPoint(x: fits ? bounds.maxX : bounds.minX, y: fits ? bounds.midY : bounds.maxY), anchor: fits ? .trailing : .bottomLeading, proposal: .unspecified)
    }

    private static func row(_ sizes: [CGSize]) -> CGFloat { sizes.map(\.width).reduce(gap, +) }
}

/// For the share menu of macOS, which gives it to the app that was chosen.
private struct SharedReport: Transferable {
    let pdf: Data
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf, exporting: \.pdf).suggestedFileName { $0.name + ".pdf" }
    }
}

private struct PageView: NSViewRepresentable {
    let page: CGPDFPage

    func makeNSView(context: Context) -> Paper { Paper(page) }
    func updateNSView(_ view: Paper, context: Context) { view.page = page }

    final class Paper: NSView {
        var page: CGPDFPage { didSet { needsDisplay = true } }

        init(_ page: CGPDFPage) {
            self.page = page
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override func draw(_ dirtyRect: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            context.setFillColor(.white)
            context.fill(bounds)
            context.scaleBy(x: bounds.width / ReportPDF.page.width, y: bounds.height / ReportPDF.page.height)
            context.drawPDFPage(page)
        }
    }
}
