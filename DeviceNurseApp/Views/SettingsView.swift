import DeviceNurseCore
import SwiftUI

/// Every change applies at once.
struct SettingsView: View {
    @Bindable private var preferences = Preferences.shared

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
            if Installation.isPortable {
                Text("These settings last until you quit: DeviceNurse is not installed on this Mac. To keep them, move it to the Applications folder.")
                    .font(.system(size: 12)).foregroundStyle(Theme.muted)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}
