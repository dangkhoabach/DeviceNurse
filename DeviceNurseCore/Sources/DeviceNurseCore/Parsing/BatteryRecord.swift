import Foundation

/// What macOS says about the battery as a whole.
public enum BatteryCondition: String, Sendable, CaseIterable {
    case good, service

    /// The words `system_profiler` puts in its JSON, which are not translated.
    public init?(systemProfiler text: String) {
        switch text {
        case "Good", "Normal": self = .good
        case "Fair", "Poor", "Check Battery", "Service Battery", "Service Recommended", "Replace Soon", "Replace Now": self = .service
        default: return nil
        }
    }
}

/// The battery as its entry in the I/O registry (`AppleSmartBattery`) describes it.
public struct BatteryRecord: Sendable, Equatable {
    public var cycles: Int?
    public var designCycles: Int?
    /// What a full charge holds now, as a share of what the battery was made to hold.
    public var capacityPercent: Double?
    public var chargePercent: Int?
    public var chargerName: String?
    public var chargerWatts: Int?
    public var isPluggedIn: Bool

    public init(registry: [String: Any]) {
        // On Apple silicon the capacities sit in a dictionary of their own; on Intel the same
        // names are at the top.
        let data = registry["BatteryData"] as? [String: Any] ?? [:]
        func number(_ key: String) -> Int? { data[key] as? Int ?? registry[key] as? Int }
        cycles = registry["CycleCount"] as? Int
        designCycles = (registry["DesignCycleCount9C"] as? Int).flatMap { $0 > 0 ? $0 : nil }
        // The nominal figure is the one System Settings rounds; the raw one moves by a few percent
        // from charge to charge. "MaxCapacity" is in mAh on Intel only: on Apple silicon it is a
        // percentage.
        let full = number("NominalChargeCapacity") ?? number("AppleRawMaxCapacity") ?? (data.isEmpty ? registry["MaxCapacity"] as? Int : nil)
        if let full, full > 0, let design = number("DesignCapacity"), design > 0 {
            // A new battery can hold a little more than it was made for.
            capacityPercent = min(100, Double(full) / Double(design) * 100)
        }
        if let now = registry["CurrentCapacity"] as? Int, let most = registry["MaxCapacity"] as? Int, most > 0 {
            chargePercent = Int((Double(now) / Double(most) * 100).rounded())
        }
        isPluggedIn = registry["ExternalConnected"] as? Bool ?? false
        let adapter = registry["AdapterDetails"] as? [String: Any]
        chargerName = (adapter?["Name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        chargerWatts = adapter?["Watts"] as? Int
    }

    public var lines: [Line] {
        [
            Line(.batteryCapacity, Reading(capacityPercent), source: .derived),
            Line(.batteryCycles, Reading(cycles)),
            Line(.batteryDesignCycles, Reading(designCycles)),
            Line(.batteryCharge, Reading(chargePercent)),
            // Without a charger there is nothing to name, and nothing wrong.
            Line(.charger, isPluggedIn ? Reading(chargerName) : .notApplicable),
            Line(.chargerPower, isPluggedIn ? Reading(chargerWatts) : .notApplicable),
        ]
    }
}
