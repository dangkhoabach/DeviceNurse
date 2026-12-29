import DeviceNurseCore
import Foundation

enum BatteryReader {
    static func read(_ profile: SystemProfile?) -> [Line] {
        let registry = Registry.service("AppleSmartBattery")
        let others: [CheckID] = [.batterySystemCapacity, .batteryCondition, .batteryTemperature]
        guard let registry, registry["BatteryInstalled"] as? Bool != false else {
            // A laptop that does not see its battery has a fault, not "no battery".
            let reading: Reading = Mac.isLaptop ? .unreadable(.missing) : .notApplicable
            return BatteryRecord(registry: [:]).lines.map { Line($0.id, reading, source: $0.source) } + others.map { Line($0, reading) }
        }
        return BatteryRecord(registry: registry).lines + [
            Line(.batterySystemCapacity, Reading(profile?.batteryPercent)),
            Line(.batteryCondition, Reading(profile?.batteryCondition?.rawValue)),
            Line(.batteryTemperature, Reading(SensorsReader.batteryTemperature())),
        ]
    }
}
