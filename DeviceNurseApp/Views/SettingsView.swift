import DeviceNurseCore
import SwiftUI

/// Every change applies at once.
struct SettingsView: View {
    @Bindable private var preferences = Preferences.shared
    @State private var checksForUpdates = AppUpdater.checksByItself
    @State private var isShowingLicenses = false

    var body: some View {
        Form {
            Section("The Check") {
                Picker(selection: $preferences.purpose) {
                    Text("I want to buy it").tag(Purpose.buying)
                    Text("It is mine").tag(Purpose.owning)
                } label: {
                    Text("This Mac")
                    Text("Activation Lock is a problem for a buyer, and a protection for the owner.")
                }
                .pickerStyle(.segmented)
            }
            Section("Appearance") {
                Picker("Theme", selection: $preferences.appearance) {
                    Text("System").tag(Preferences.Appearance.system)
                    Text("Light", comment: "The light look").tag(Preferences.Appearance.light)
                    Text("Dark").tag(Preferences.Appearance.dark)
                }
                .pickerStyle(.segmented)
                Picker("Language", selection: Binding(get: { AppLocale.selected }, set: { preferences.language = $0 })) {
                    Text(verbatim: "VI").tag(AppLocale.vi)
                    Text(verbatim: "EN").tag(AppLocale.en)
                }
                .pickerStyle(.segmented)
            }
            if AppUpdater.isAvailable {
                Section("Updates") {
                    Toggle("Check for updates automatically", isOn: Binding(get: { checksForUpdates }, set: {
                        checksForUpdates = $0
                        AppUpdater.checksByItself = $0
                    }))
                    HStack {
                        Text("Asks updates.dangkhoabach.vn once a day. Nothing about you or this Mac is sent.").note()
                        Spacer()
                        Button("Check Now") { AppUpdater.checkForUpdates() }
                    }
                }
            }
            Section("Third-Party Software") {
                LabeledContent(String("Sparkle"), value: "MIT")
                HStack {
                    Spacer()
                    Button("Show Licenses") { isShowingLicenses = true }
                }
            }
            if Installation.isPortable {
                Text("These settings last until you quit: DeviceNurse is not installed on this Mac. To keep them, move it to the Applications folder.")
                    .note()
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .toggleStyle(.switch)
        .sheet(isPresented: $isShowingLicenses) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Third-Party Software").heading(17)
                ScrollView { Text(verbatim: Self.licenses).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.secondaryText).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                HStack {
                    Spacer()
                    MainButton("Done") { isShowingLicenses = false }.keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
            .frame(width: 640, height: 460)
            .background(Theme.card)
            .environment(\.locale, AppLocale.selected.locale)
        }
    }

    private static var licenses: String {
        Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }
}

private extension Text {
    func note() -> some View { font(.system(size: 12)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true) }
}
