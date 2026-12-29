import DeviceNurseCore
import Foundation

enum SensorsReader {
    static func read() -> [Line] {
        let monitor = VitalsMonitor(), temperatures = monitor.temperatures, fans = monitor.fanCount
        func fastest(_ value: String) -> Reading { fans == 0 ? .notApplicable : Reading(monitor.fans(value).max()) }
        let found = Registry.values(of: ["LDCM_LiquidDetected"])
        let liquid = found["LDCM_LiquidDetected"]?.compactMap { $0 as? Bool }
        let lid = LidAngle.read(), light = AmbientLight.reading
        return [
            Line(.temperatureSensors, .number(temperatures.count)),
            Line(.hottestSensor, Reading(temperatures.max())),
            Line(.fans, monitor.isMissing ? .unreadable(.missing) : .number(fans)),
            Line(.fanSpeed, fastest("Ac")),
            Line(.fanTopSpeed, fastest("Mx")),
            Line(.lidAngle, lid),
            // Neither is on every model, and a Mac without one lacks nothing.
            Line(.ambientLight, light),
            Line(.liquidInPort, liquid.map { .flag($0.contains(true)) } ?? .notApplicable),
            Line(.lidMovement, lid == .notApplicable ? .notApplicable : .unreadable(.notTried)),
            Line(.lightChange, light == .notApplicable ? .notApplicable : .unreadable(.notTried)),
            Line(.partsAndService, partsAndService),
        ]
    }

    /// System Settings lists the parts that were replaced on Macs with Apple silicon, from macOS 26.
    private static var partsAndService: Reading {
        #if arch(arm64)
        if Mac.isVirtual { return .notApplicable }
        if #available(macOS 26, *) { return .unreadable(.notTried) }
        return .unreadable(.missing)
        #else
        return .notApplicable
        #endif
    }

    static func batteryTemperature() -> Double? {
        if let celsius = SMC()?.number("TB0T"), ThermalSensors.plausible.contains(celsius) { return celsius }
        return ThermalSensors()?.sample().filter { $0.name == "gas gauge battery" }.map(\.celsius).max()
    }
}
