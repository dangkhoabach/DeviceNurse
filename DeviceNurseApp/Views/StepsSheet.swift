import AppKit
import PDFKit
import SwiftUI

/// Steps to follow, from Apple's own support pages.
struct StepsSheet: View {
    let kind: Navigation.Sheet
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StepsText(kind: kind)
            HStack(spacing: 14) {
                Link("Apple’s own page", destination: URL(string: "https://support.apple.com/\(address)")!).foregroundStyle(Theme.accentText)
                Spacer()
                // It is needed beside a Mac that can't open this app yet.
                if kind == .notSetUp { Button("Print…") { print() }.sideButton() }
                MainButton("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(.top, 20)
        }
        .padding(24)
        .frame(width: kind == .notSetUp ? 580 : 500)
        .background(Theme.card)
    }

    private var address: String {
        switch kind {
        case .seller: "102541"
        case .certainty: "102664"
        case .notSetUp: "102550"
        }
    }

    private func print() {
        guard let window = NSApp.keyWindow, let operation = PDFDocument(data: Self.page(kind))?.printOperation(for: .shared, scalingMode: .pageScaleToFit, autoRotate: false) else { return }
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    /// The steps on a white sheet of A4, whatever the window looks like. A view that is in no window prints as nothing.
    static func page(_ kind: Navigation.Sheet) -> Data {
        let data = NSMutableData(), margin: CGFloat = 64
        var paper = ReportPDF.page
        let renderer = ImageRenderer(content: StepsText(kind: kind).frame(width: paper.width - 2 * margin).environment(\.locale, AppLocale.selected.locale).environment(\.colorScheme, .light))
        renderer.render { size, draw in
            guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &paper, nil) else { return }
            context.beginPDFPage(nil)
            context.translateBy(x: margin, y: paper.height - margin - size.height)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        return data as Data
    }
}

private struct StepsText: View {
    let kind: Navigation.Sheet

    private var title: (LocalizedStringKey, advice: LocalizedStringKey) {
        switch kind {
        case .seller: ("For the seller: free this Mac", "It takes a minute. Nothing on the Mac is deleted.")
        case .certainty: ("How to be sure nobody holds this Mac", "Only Apple’s servers know for certain, and a Mac asks them while it is set up.")
        case .notSetUp: ("When the Mac still says Hello", "A Mac that was erased can’t open apps yet, and that is the best moment to find out who it belongs to.")
        }
    }

    private var steps: [LocalizedStringKey] {
        switch kind {
        case .seller: [
            "On this Mac, open System Settings and click your name.",
            "Click iCloud, then See All, then Find My Mac.",
            "Switch it off and type the password of your Apple Account.",
            "In DeviceNurse, press Read Again. Activation Lock has to say Off.",
        ]
        case .certainty: [
            "Let the seller erase the Mac: System Settings, General, Transfer or Reset, Erase All Content and Settings.",
            "Let it start again and choose a language. Connect it to Wi-Fi: without a network it can’t ask Apple.",
            "If it asks for somebody’s Apple Account, or says Remote Management, it is locked or belongs to an organization. Do not pay.",
            "If it goes on to make a new account, nobody holds it. Then pay.",
        ]
        case .notSetUp: [
            "Let Apple test the parts first. Shut the Mac down, hold the power button until the startup options appear, and press Command-D. On a Mac with Intel, switch it on and hold D.",
            "Start it again, choose a language and connect it to Wi-Fi. Without a network it can’t ask Apple.",
            "If it asks for somebody’s Apple Account, it is locked. If it says Remote Management, it belongs to an organization. Do not pay.",
            "If it goes on, make an account for the test, without an Apple Account. Then open DeviceNurse from a USB disk and do the Quick Check.",
            "When you are done, erase it again: System Settings, General, Transfer or Reset, Erase All Content and Settings.",
        ]
        }
    }

    private var note: LocalizedStringKey? {
        switch kind {
        case .seller: "The seller is not here? They can sign in at iCloud.com/find on any device, choose this Mac and remove it."
        case .certainty: nil
        case .notSetUp: "No time for an account? In the startup options choose Options, then Utilities, Terminal, and run devicenurse.sh from the USB disk. It reads the battery and the drive there, but not who the Mac belongs to."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title.0).heading(17)
                Text(title.advice).font(.system(size: 13)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 16)
            VStack(alignment: .leading, spacing: 13) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(verbatim: "\(index + 1)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Theme.accentText)
                            .frame(width: 24, height: 24).background(Theme.selection, in: Circle())
                        Text(step).font(.system(size: 13.5)).foregroundStyle(Theme.text).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let note { Text(note).font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 16) }
        }
    }
}
