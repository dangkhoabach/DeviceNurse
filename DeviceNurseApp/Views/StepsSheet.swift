import SwiftUI

/// Steps to follow, from Apple's own support pages.
struct StepsSheet: View {
    let kind: Navigation.Sheet
    @Environment(\.dismiss) private var dismiss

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
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(kind == .seller ? "For the seller: free this Mac" : "How to be sure nobody holds this Mac").heading(17)
                Text(kind == .seller ? "It takes a minute. Nothing on the Mac is deleted." : "Only Apple’s servers know for certain, and a Mac asks them while it is set up.")
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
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
            if kind == .seller {
                Text("The seller is not here? They can sign in at iCloud.com/find on any device, choose this Mac and remove it.")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.secondaryText).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
            }
            HStack {
                Link("Apple’s own page", destination: URL(string: kind == .seller ? "https://support.apple.com/102541" : "https://support.apple.com/102664")!).foregroundStyle(Theme.accentText)
                Spacer()
                MainButton("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(.top, 20)
        }
        .padding(24)
        .frame(width: 500)
        .background(Theme.card)
    }
}
