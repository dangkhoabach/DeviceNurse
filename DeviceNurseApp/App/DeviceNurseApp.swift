import DeviceNurseCore
import DeviceNurseReaders
import SwiftUI

@main
struct DeviceNurseApp: App {
    var body: some Scene {
        Window(Text(verbatim: "DeviceNurse"), id: "main") { ReadingsList() }
    }
}

/// Every line as it was read, until the overview takes its place.
struct ReadingsList: View {
    @State private var groups: [(group: CheckGroup, lines: [Line])] = []

    var body: some View {
        List(groups, id: \.group) { found in
            Section(found.group.rawValue) {
                ForEach(found.lines.filter { !$0.id.isPrivate }, id: \.id) { line in
                    LabeledContent(line.id.rawValue) { Text(verbatim: "\(line.reading)") }
                }
            }
        }
        .frame(minWidth: 480, minHeight: 360)
        .task { for await (group, lines) in Scan.run() { groups.append((group, lines)) } }
    }
}
