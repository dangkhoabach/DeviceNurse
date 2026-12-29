import CoreWLAN
import DeviceNurseCore

/// Wi-Fi and Bluetooth. The name of the network is neither needed nor asked for: macOS would ask
/// for the location of the Mac first.
enum ConnectionsReader {
    static func read(_ profile: SystemProfile?) -> [Line] {
        wifi() + [Line(.bluetooth, bluetooth(profile))]
    }

    private static let details: [CheckID] = [.wifiSignal, .wifiNoise, .wifiRate, .wifiStandard]

    private static func wifi() -> [Line] {
        guard let interface = CWWiFiClient.shared().interface() else {
            return [Line(.wifi, Mac.isVirtual ? .notApplicable : .flag(false))] + details.map { Line($0, .notApplicable) }
        }
        guard interface.powerOn() else { return ([.wifi] + details).map { Line($0, .unreadable(.switchedOff)) } }
        // Connected to nothing, the radio reports zeros.
        let signal = interface.rssiValue()
        guard signal != 0 else { return [Line(.wifi, .flag(true))] + details.map { Line($0, .unreadable(.missing)) } }
        return [
            Line(.wifi, .flag(true)),
            Line(.wifiSignal, .number(signal)),
            Line(.wifiNoise, .number(interface.noiseMeasurement())),
            Line(.wifiRate, .number(interface.transmitRate())),
            Line(.wifiStandard, Reading(standard(interface.activePHYMode()))),
        ]
    }

    static func standard(_ mode: CWPHYMode) -> String? {
        switch mode.rawValue {
        case 1: "802.11a"
        case 2: "802.11b"
        case 3: "802.11g"
        case 4: "802.11n"
        case 5: "802.11ac"
        case 6: "802.11ax"
        case 7: "802.11be"
        default: nil
        }
    }

    private static func bluetooth(_ profile: SystemProfile?) -> Reading {
        switch (profile?.hasBluetooth, profile?.bluetoothIsOn) {
        case (_, true): .flag(true)
        case (_, false): .unreadable(.switchedOff)
        case (false, _): Mac.isVirtual ? .notApplicable : .flag(false)
        default: .unreadable(.missing)
        }
    }
}
