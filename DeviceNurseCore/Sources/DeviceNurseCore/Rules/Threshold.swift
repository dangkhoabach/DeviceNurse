import Foundation

/// Every number a verdict rests on, in one place: the app, the reports and the Terminal script
/// take them from here, and a line always shows the one it was judged by.
public enum Threshold: String, Sendable, Codable, CaseIterable {
    /// Apple designs its laptop batteries to keep 80% of their capacity at the design cycle count.
    /// https://support.apple.com/102888
    case batteryCapacityWorthALook
    /// Used only when the battery does not name its own design cycle count.
    case batteryDesignCycles
    /// The NVMe specification names no early level, only 100. 80 is this app's own choice.
    case driveWearWorthALook
    /// The endurance the maker expected of the drive is used up.
    case driveWearUsedUp

    public var value: Double {
        switch self {
        case .batteryCapacityWorthALook: 80
        case .batteryDesignCycles: 1_000
        case .driveWearWorthALook: 80
        case .driveWearUsedUp: 100
        }
    }
}
