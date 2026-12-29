import DeviceNurseCore
import Foundation

/// Whether this Mac is free to change hands. Nothing here needs an administrator.
enum LocksReader {
    static func read(_ profile: SystemProfile?) async -> [Line] {
        async let enrollment = Tool("/usr/bin/profiles", "status", "-type", "enrollment").run()
        async let fileVault = Tool("/usr/bin/fdesetup", "status").run()
        async let integrity = Tool("/usr/bin/csrutil", "status").run()
        async let signedVolume = Tool("/usr/bin/csrutil", "authenticated-root", "status").run()
        async let users = Tool("/usr/bin/dscl", ".", "-list", "/Users", "UniqueID").run()

        // An Intel Mac without a T2 chip has neither Activation Lock nor Secure Boot.
        let hasNoLockChip = !Mac.isAppleSilicon && profile?.hasSecurityChip == false
        func chipLine(_ id: CheckID, _ value: Bool?) -> Line { Line(id, value == nil && hasNoLockChip ? .notApplicable : Reading(value)) }
        func profiles(_ id: CheckID, _ kind: SystemProfile.ProfileKind) -> Line {
            Line(id, Reading(profile?.profiles.map { $0.filter { $0 == kind }.count }))
        }

        return await [
            chipLine(.activationLock, profile?.activationLock),
            Line(.mdmEnrollment, enrollment.reading { EnrollmentStatus(output: $0).isEnrolled }),
            Line(.automatedEnrollment, enrollment.reading { EnrollmentStatus(output: $0).isAutomated }),
            Line(.enrollmentTraces, traces()),
            Line(.blockedAppleServers, blockedServers()),
            profiles(.managedProfiles, .managed),
            profiles(.otherProfiles, .other),
            profiles(.screenTimeProfiles, .screenTime),
            Line(.findMy, findMy()),
            Line(.fileVault, fileVault.reading(ToolAnswer.fileVault)),
            Line(.systemIntegrity, integrity.reading(ToolAnswer.systemIntegrity)),
            chipLine(.secureBoot, profile?.isFullSecurity),
            Line(.signedSystemVolume, signedVolume.reading(ToolAnswer.systemIntegrity)),
            Line(.userAccounts, users.count(ToolAnswer.accounts)),
        ]
    }

    static func traces(in folder: String = "/var/db/ConfigurationProfiles/Settings") -> Reading {
        do {
            return .number(EnrollmentTraces.count(in: try FileManager.default.contentsOfDirectory(atPath: folder)))
        } catch { return .unreadable(ReadFailure(error)) }
    }

    static func blockedServers(in file: String = "/etc/hosts") -> Reading {
        do {
            // Not every hosts file is clean UTF-8, and one odd byte must not hide the rest.
            let text = String(decoding: try Data(contentsOf: URL(filePath: file)), as: UTF8.self)
            return .number(HostsFile.blockedServers(in: text).count)
        } catch { return .unreadable(ReadFailure(error)) }
    }

    /// There from the moment Find My was first switched on. Without the file nothing is known.
    static func findMy(in file: String = "/Library/Preferences/com.apple.FindMyMac.plist") -> Reading {
        do {
            let plist = try PropertyListSerialization.propertyList(from: try Data(contentsOf: URL(filePath: file)), format: nil)
            return Reading((plist as? [String: Any])?["FMMEnabled"] as? Bool)
        } catch { return .unreadable(ReadFailure(error)) }
    }
}

extension Tool.Output {
    func count(_ parse: (String) -> Int?) -> Reading {
        switch self {
        case .failed(let failure): .unreadable(failure)
        case .text(let text): parse(text).map { .number($0) } ?? .unreadable(.notUnderstood)
        }
    }
}

extension ReadFailure {
    init(_ error: any Error) {
        self = switch (error as? CocoaError)?.code {
        case .fileReadNoPermission: .noPermission
        case .fileReadCorruptFile, .propertyListReadCorrupt: .notUnderstood
        default: .missing
        }
    }
}
