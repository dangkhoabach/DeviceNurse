import DeviceNurseCore
import Foundation

/// Every word about a reading, for people who do not know Macs well. Nothing here decides anything:
/// verdicts and limits come from the rules.
@MainActor
enum Wording {
    static func name(_ group: CheckGroup) -> String {
        switch group {
        case .locks: words("Locks")
        case .identity: words("Identity")
        case .battery: words("Battery")
        case .storage: words("Drive")
        case .connections: words("Connections")
        case .sensors: words("Sensors")
        }
    }

    static func symbol(_ group: CheckGroup) -> String {
        switch group {
        case .locks: "lock"
        case .identity: "laptopcomputer"
        case .battery: "battery.75percent"
        case .storage: "internaldrive"
        case .connections: "wifi"
        case .sensors: "thermometer.medium"
        }
    }

    static func name(_ verdict: Verdict) -> String {
        switch verdict {
        case .good: words("Good")
        case .worthALook: words("Worth a look")
        case .problem: words("Problem")
        case .untested: words("Not tested")
        case .notApplicable: words("Not on this Mac")
        }
    }

    /// "1 Problem, 7 Good": the marks of a group for VoiceOver.
    static func summary(of marks: [Verdict]) -> String {
        [Verdict.problem, .worthALook, .good, .untested].compactMap { verdict in
            let count = marks.count { $0 == verdict }
            return count > 0 ? "\(count) \(name(verdict))" : nil
        }.joined(separator: ", ")
    }

    static func name(_ id: CheckID) -> String {
        switch id {
        case .activationLock: words("Activation Lock")
        case .mdmEnrollment: words("Managed by an organization")
        case .automatedEnrollment: words("Assigned to an organization at Apple")
        case .enrollmentTraces: words("Traces of an organization")
        case .blockedAppleServers: words("Apple servers blocked on this Mac")
        case .managedProfiles: words("Profiles of an organization")
        case .otherProfiles: words("Profiles installed by hand")
        case .screenTimeProfiles: words("Screen Time profiles")
        case .findMy: words("Find My")
        case .fileVault: words("FileVault")
        case .systemIntegrity: words("System Integrity Protection")
        case .secureBoot: words("Secure startup")
        case .signedSystemVolume: words("Signed system volume")
        case .userAccounts: words("Accounts on this Mac")

        case .modelName: words("Model")
        case .modelIdentifier: words("Model identifier")
        case .partNumber: words("Part number")
        case .salesRegion: words("Made for the region")
        case .serialNumber: words("Serial number")
        case .chip: words("Processor")
        case .performanceCores: words("Performance cores")
        case .efficiencyCores: words("Efficiency cores")
        case .graphics: words("Graphics")
        case .graphicsCores: words("Graphics cores")
        case .memory: words("Memory")
        case .memoryKind: words("Kind of memory")
        case .systemVersion: words("macOS")
        case .newestSystem: words("Newest macOS it can run")
        case .virtualMachine: words("Virtual machine")

        case .batteryCapacity: words("Capacity")
        case .batterySystemCapacity: words("Capacity, as macOS shows it")
        case .batteryCycles: words("Charge cycles")
        case .batteryDesignCycles: words("Cycles it was made for")
        case .batteryCondition: words("Condition, as macOS sees it")
        case .batteryCharge: words("Charged to")
        case .batteryTemperature, .driveTemperature: words("Temperature")
        case .charger: words("Charger")
        case .chargerPower: words("Charger power")

        case .driveModel: words("Drive model")
        case .driveSize: words("Size")
        case .driveFree: words("Free")
        case .driveSMART: words("The drive’s own health test")
        case .driveWear: words("Wear")
        case .driveSpare: words("Spare blocks left")
        case .driveWarnings: words("Warnings from the drive")
        case .driveMediaErrors: words("Data errors")
        case .driveWritten: words("Written so far")
        case .driveRead: words("Read so far")
        case .drivePowerOnHours: words("Hours in use")
        case .drivePowerCycles: words("Times switched on")
        case .driveUnsafeShutdowns: words("Times the power was cut")

        case .wifi: words("Wi-Fi")
        case .wifiSignal: words("Wi-Fi signal")
        case .wifiNoise: words("Wi-Fi noise")
        case .wifiRate: words("Wi-Fi speed")
        case .wifiStandard: words("Wi-Fi standard in use")
        case .bluetooth: words("Bluetooth")

        case .temperatureSensors: words("Temperature sensors")
        case .hottestSensor: words("Hottest sensor")
        case .fans: words("Fans")
        case .fanSpeed: words("Fan speed")
        case .fanTopSpeed: words("Top fan speed")
        case .lidAngle: words("Lid angle")
        case .ambientLight: words("Light around the Mac")
        case .liquidInPort: words("Liquid in a port")
        }
    }

    /// What a line means to somebody who has never heard of it.
    static func meaning(_ id: CheckID) -> String {
        switch id {
        case .activationLock: words("The Mac is tied to an Apple Account. After it is erased, macOS asks for that account: without its password nobody can use the Mac.")
        case .mdmEnrollment: words("A company or a school can change settings, install apps, lock this Mac and erase it from afar.")
        case .automatedEnrollment: words("Apple’s records can say that this Mac belongs to an organization. Then it is managed again after every erase, whoever owns it.")
        case .enrollmentTraces: words("Files that are left behind when a Mac was set up for an organization. They raise a question; they prove nothing.")
        case .blockedAppleServers: words("Somebody told this Mac not to reach the servers that know whether it belongs to an organization. That is how such a Mac is made to look free.")
        case .managedProfiles: words("Settings that an organization put on this Mac and that its user can’t remove.")
        case .otherProfiles: words("Settings installed from a file. Many are harmless, such as one for a Wi-Fi network. Ask what each is for, or remove it in System Settings.")
        case .screenTimeProfiles: words("Screen Time makes these by itself. They are nobody’s management.")
        case .findMy: words("While Find My is on, Activation Lock is too. The seller has to switch it off.")
        case .fileVault: words("Encrypts the drive, so that nobody reads it without the password.")
        case .systemIntegrity: words("Keeps software from changing macOS itself. It is on unless somebody switched it off on purpose.")
        case .secureBoot: words("Starts only a macOS that Apple has signed. Full Security is how every Mac leaves the factory.")
        case .signedSystemVolume: words("macOS checks that no file of the system was changed. It is on unless somebody switched it off on purpose.")
        case .userAccounts: words("Accounts of people. A Mac that is sold should be erased and have none.")

        case .modelName: words("Compare it with what the seller wrote.")
        case .modelIdentifier: words("The name Apple’s software uses for this model.")
        case .partNumber: words("Also on the box. Its first letter usually tells how the Mac was sold: M new, F refurbished by Apple, N as a replacement.")
        case .salesRegion: words("The country it was made to be sold in, for example LL for the United States and J for Japan. It decides the keyboard and the plug, and a guarantee can depend on it.")
        case .serialNumber: words("Has to be the same as on the bottom of the Mac and on the box. With it, checkcoverage.apple.com tells what guarantee is left.")
        case .chip: words("Compare it with what the seller wrote.")
        case .performanceCores: words("The cores for heavy work.")
        case .efficiencyCores: words("The cores for light work, which save the battery.")
        case .graphics, .graphicsCores: words("The part that draws the screen. The same model is sold with more or fewer cores.")
        case .memory: words("Compare it with what the seller wrote. On most Macs it can’t be enlarged later.")
        case .memoryKind: words("The type of memory and who made it.")
        case .systemVersion: words("The macOS that runs now.")
        case .newestSystem: words("From Apple’s list of supported models. A Mac that can’t run the newest macOS stops getting security updates after some years.")
        case .virtualMachine: words("This macOS runs inside an app on another computer. What is read here says nothing about a real Mac.")

        case .batteryCapacity: words("What a full charge holds now, compared with a new battery. A worn battery is safe to use; it runs out sooner.")
        case .batterySystemCapacity: words("The figure in System Settings. macOS rounds it, and evens it out over days.")
        case .batteryCycles: words("One cycle is one full charge used up, in one go or in parts.")
        case .batteryDesignCycles: words("The battery itself says how many cycles it was made for.")
        case .batteryCondition: words("macOS asks for a service only when the battery can no longer be relied on.")
        case .batteryCharge: words("How full the battery is right now.")
        case .batteryTemperature: words("A battery is warm while it charges and during heavy work.")
        case .charger: words("What the charger says it is. One without a name is not made by Apple, which need not be bad.")
        case .chargerPower: words("What the charger can give. Too little charges slowly, or not at all under heavy work.")

        case .driveModel: words("Drives made by Apple have a name that begins with APPLE SSD.")
        case .driveSize: words("Compare it with what the seller wrote.")
        case .driveFree: words("Free for new files.")
        case .driveSMART: words("The drive tests itself all the time. When it says that it is failing, save what is on it at once.")
        case .driveWear: words("How much of the writing its maker expected of the drive is used up. At 100% it need not fail, but nobody promises anything any more.")
        case .driveSpare: words("Blocks kept back to replace worn ones. It starts at 100%.")
        case .driveWarnings: words("What the drive itself calls critical.")
        case .driveMediaErrors: words("Times the drive could not give back what was written to it.")
        case .driveWritten: words("Everything written since the drive was new. It is what wears a drive.")
        case .driveRead: words("Everything read since the drive was new. Reading does not wear it.")
        case .drivePowerOnHours: words("Time the drive was at work, not the time the Mac was on. A Mac sold as new has very few.")
        case .drivePowerCycles: words("On a Mac the drive is switched off and on often, so a high number is normal.")
        case .driveUnsafeShutdowns: words("Happens on a crash, or when the power button is held down. Every Mac has some; very many are worth a question.")
        case .driveTemperature: words("It rises while a lot is read or written.")

        case .wifi, .bluetooth: words("Whether this Mac has a radio that answers.")
        case .wifiSignal: words("Closer to zero is stronger: −50 is strong, −80 is weak. It depends on the router and the walls.")
        case .wifiNoise: words("Further from zero is quieter, and better.")
        case .wifiRate: words("What this Mac and the router agreed on, not the speed of the internet.")
        case .wifiStandard: words("The newest one that both this Mac and the router know.")

        case .temperatureSensors: words("How many sensors give a reading that makes sense.")
        case .hottestSensor: words("At rest 30 to 60 °C is common. Under heavy work the processor goes far higher, by design.")
        case .fans: words("A MacBook Air with Apple silicon has none, by design.")
        case .fanSpeed: words("On Macs with Apple silicon the fans often stand still until there is real work.")
        case .fanTopSpeed: words("The fastest the fans are allowed to turn.")
        case .lidAngle: words("Move the lid and read again: the number has to follow.")
        case .ambientLight: words("Dims the screen and lights the keyboard. Cover the notch and read again: the number has to fall.")
        case .liquidInPort: words("Some models feel liquid in a USB-C port and stop charging through it.")
        }
    }

    /// What a verdict was held against, in words. `nil` for a line that is only there to be known.
    static func yardstick(_ id: CheckID, _ board: Board) -> String? {
        guard Rules.isJudged(id) else { return nil }
        return switch id {
        case .activationLock: words("For a buyer it has to be off. For the owner it is good when it is on.")
        case .mdmEnrollment, .automatedEnrollment, .managedProfiles: words("For a buyer there must be none. On a work or school Mac it is normal.")
        case .enrollmentTraces: words("One trace is worth a question. None proves nothing.")
        case .findMy: words("For a buyer it has to be off.")
        case .blockedAppleServers: words("There has to be none.")
        case .otherProfiles: words("One is worth a question.")
        case .systemIntegrity, .secureBoot, .signedSystemVolume: words("On, as it leaves the factory.")
        case .virtualMachine: words("A Mac you can hold is not one.")
        case .batteryCapacity: words("\(percent(Threshold.batteryCapacityWorthALook.value)): Apple designs its batteries to keep up to that much at their last cycle.")
        case .batteryCycles: words("\(count(board.judgement(id)?.limit ?? Threshold.batteryDesignCycles.value)) cycles, the number this battery was made for.")
        case .batteryCondition: words("macOS has to say that it is good.")
        case .driveSMART: words("The drive has to pass.")
        case .driveWear: words("Worth a look from \(percent(Threshold.driveWearWorthALook.value)), which is this app’s own choice. Used up at \(percent(Threshold.driveWearUsedUp.value)), as its maker sees it.")
        case .driveWarnings: words("There has to be none. A warning about heat alone can pass.")
        case .driveMediaErrors: words("There has to be none.")
        case .wifi, .bluetooth: words("Every Mac has one.")
        case .liquidInPort: words("It has to be dry.")
        default: nil
        }
    }

    /// A few words under the name of a line, where its value alone would mislead.
    static func note(_ line: Line) -> String? {
        switch line.reading {
        case .unreadable(let reason): reasonText(reason)
        case .value where line.id == .automatedEnrollment && line.reading.flag == false: words("No sign of it on this Mac. That is not proof.")
        case .value, .notApplicable: nil
        }
    }

    static func reasonText(_ reason: ReadFailure) -> String {
        switch reason {
        case .missing: words("macOS did not give this value.")
        case .noPermission: words("This account may not read it.")
        case .timedOut: words("The tool of macOS took too long to answer.")
        case .notUnderstood: words("macOS gave an answer this app does not know.")
        case .busy: words("Another app was reading it. Read again.")
        case .switchedOff: words("It is switched off. Switch it on and read again.")
        }
    }

    // MARK: - Values

    static func value(_ line: Line) -> String {
        switch line.reading {
        case .unreadable: words("Not tested")
        case .notApplicable: words("Not on this Mac")
        case .value(.text(let text)): self.text(text, line.id)
        case .value(.flag(let flag)): self.flag(flag, line.id)
        case .value(.number(let number)): self.number(number, line.id)
        }
    }

    private static func flag(_ flag: Bool, _ id: CheckID) -> String {
        switch id {
        case .mdmEnrollment, .virtualMachine: flag ? words("Yes") : words("No")
        case .automatedEnrollment: flag ? words("Yes") : words("No sign")
        case .secureBoot: flag ? words("Full Security") : words("Reduced")
        case .driveSMART: flag ? words("Passed") : words("Failing")
        case .wifi, .bluetooth: flag ? words("Works") : words("Not found")
        case .liquidInPort: flag ? words("Liquid") : words("Dry")
        default: flag ? words("On") : words("Off")
        }
    }

    private static func text(_ text: String, _ id: CheckID) -> String {
        switch id {
        case .batteryCondition: text == BatteryCondition.good.rawValue ? words("Good") : words("Service recommended")
        case .wifiStandard: ["802.11n": "Wi-Fi 4", "802.11ac": "Wi-Fi 5", "802.11ax": "Wi-Fi 6", "802.11be": "Wi-Fi 7"][text].map { "\($0) (\(text))" } ?? text
        case .driveWarnings:
            DriveWarning.list(text).isEmpty ? words("None") : DriveWarning.list(text).map(name).joined(separator: ", ")
        default: text
        }
    }

    private static func name(_ warning: DriveWarning) -> String {
        switch warning {
        case .spareBelowThreshold: words("Spare blocks are running out")
        case .temperature: words("Too hot")
        case .reliabilityDegraded: words("No longer reliable")
        case .readOnly: words("Can only be read")
        case .memoryBackupFailed, .persistentMemoryUnreliable: words("Its memory is not safe")
        }
    }

    private static func number(_ number: Double, _ id: CheckID) -> String {
        switch id {
        case .managedProfiles, .otherProfiles, .screenTimeProfiles, .enrollmentTraces, .blockedAppleServers, .driveMediaErrors:
            return number == 0 ? words("None") : count(number)
        case .newestSystem: return "macOS \(Int(number))"
        case .memory: return bytes(number, .memory)
        case .fanSpeed where number < 1: return words("Standing still")
        default: break
        }
        return switch id.unit {
        case .percent: percent(number)
        case .bytes: bytes(number, .file)
        case .celsius: "\(count(number.rounded())) °C"
        case .hours: words("\(Int(number)) hours")
        case .rpm: words("\(count(number.rounded())) rpm")
        case .watts: "\(count(number)) W"
        case .dBm: (number < 0 ? "−" : "") + "\(count(abs(number))) dBm"
        case .megabitsPerSecond: "\(count(number)) Mbps"
        case .degrees: "\(count(number.rounded()))°"
        case .lux: "\(count(number)) lux"
        case nil: count(number)
        }
    }

    private static var locale: Locale { AppLocale.selected.locale }

    static func count(_ number: Double) -> String { number.formatted(.number.precision(.fractionLength(0)).locale(locale)) }

    /// Rounded down: 79.96% is under a limit of 80%, and has to look like it.
    static func percent(_ number: Double) -> String {
        number.formatted(.number.precision(.fractionLength(0...1)).rounded(rule: .down).locale(locale)) + "%"
    }

    private static func bytes(_ number: Double, _ style: ByteCountFormatStyle.Style) -> String {
        Int64(number).formatted(.byteCount(style: style).locale(locale))
    }

    static func seconds(_ duration: Duration) -> String {
        words("\((duration / .seconds(1)).formatted(.number.precision(.fractionLength(1)).locale(locale))) seconds")
    }
}
