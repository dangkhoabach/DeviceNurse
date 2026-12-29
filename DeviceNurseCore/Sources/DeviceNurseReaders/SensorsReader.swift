import DeviceNurseCore
import Foundation

enum SensorsReader {
    static func read() -> [Line] {
        let smc = SMC()
        let sensors = ThermalSensors()?.sample().map(\.celsius) ?? []
        // Intel Macs publish their temperatures through the SMC only.
        let temperatures = sensors.isEmpty ? SMC.processorKeys.compactMap { smc?.number($0) }.filter(ThermalSensors.plausible.contains) : sensors
        let fans = smc?.number("FNum").map { Int($0) } ?? 0
        func fastest(_ suffix: String) -> Reading {
            fans == 0 ? .notApplicable : Reading((0..<fans).compactMap { smc?.number("F\($0)\(suffix)") }.max())
        }
        let found = Registry.values(of: ["LDCM_LiquidDetected"])
        let liquid = found["LDCM_LiquidDetected"]?.compactMap { $0 as? Bool }
        let lid = LidAngle.read(), light = AmbientLight.reading
        return [
            Line(.temperatureSensors, .number(temperatures.count)),
            Line(.hottestSensor, Reading(temperatures.max())),
            Line(.fans, smc == nil ? .unreadable(.missing) : .number(fans)),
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
