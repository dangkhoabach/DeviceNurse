import DeviceNurseCore
import DeviceNurseReaders
import Foundation

// Prints every line for this Mac and when its group was ready. The serial number stays hidden
// unless asked for with --serial. --owner judges for the owner of the Mac instead of a buyer.
let rules = Rules(purpose: CommandLine.arguments.contains("--owner") ? .owning : .buying)
let showsSerial = CommandLine.arguments.contains("--serial")
let start = ContinuousClock.now
var groups: [(CheckGroup, [Line], Duration)] = []
for await (group, lines) in Scan.run() { groups.append((group, lines, .now - start)) }
let all = groups.flatMap(\.1)

for (group, lines, time) in groups {
    print("\n\(group.rawValue): \(rules.judge(group, in: all)?.rawValue ?? "to be known"), after \(time.formatted(.units(allowed: [.milliseconds])))")
    for line in lines {
        let judgement = rules.judge(line, among: all)
        let value = switch line.reading {
        case .value(.text(let text)): line.id.isPrivate && !showsSerial ? "(hidden)" : text
        case .value(.number(let number)): number.formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) + (line.id.unit.map { " \($0.rawValue)" } ?? "")
        case .value(.flag(let flag)): flag ? "yes" : "no"
        case .notApplicable: "-"
        case .unreadable(let reason): "not readable: \(reason.rawValue)"
        }
        let limit = judgement.limit.map { " (limit \($0.formatted()))" } ?? ""
        print("  \(line.id.rawValue.padding(toLength: 32, withPad: " ", startingAt: 0))\(value)  \(judgement.verdict.map { "[\($0.rawValue)]" } ?? "")\(limit)")
    }
}
