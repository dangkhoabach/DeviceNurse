import DeviceNurseCore
import Foundation

/// Reads heat, fans and battery again and again, over connections it keeps open.
public final class VitalsMonitor {
    private let smc = SMC()
    private let sensors = ThermalSensors()

    public init() {}

    public func read() -> Vitals {
        let battery = Registry.service("AppleSmartBattery").map(BatteryRecord.init)
        return Vitals(celsius: temperatures.max(), rpm: fans("Ac").max(), heat: Self.heat, charge: battery?.chargePercent, isPluggedIn: battery?.isPluggedIn ?? true)
    }

    var isMissing: Bool { smc == nil }
    var fanCount: Int { smc?.number("FNum").map { Int($0) } ?? 0 }

    /// One value of every fan: "Ac" how fast it turns, "Mx" how fast it can.
    func fans(_ value: String) -> [Double] { (0..<fanCount).compactMap { smc?.number("F\($0)\(value)") } }

    var temperatures: [Double] {
        let found = sensors?.sample().map(\.celsius) ?? []
        // Intel Macs publish their temperatures through the SMC only.
        return found.isEmpty ? SMC.processorKeys.compactMap { smc?.number($0) }.filter(ThermalSensors.plausible.contains) : found
    }

    private static var heat: HeatLevel {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        // Something new can only be worse.
        @unknown default: .critical
        }
    }
}

/// When this Mac was switched on or restarted.
public var bootDate: Date? {
    var time = timeval(), size = MemoryLayout<timeval>.size
    guard sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0 else { return nil }
    return Date(timeIntervalSince1970: Double(time.tv_sec))
}
