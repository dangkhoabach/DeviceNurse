import Foundation

/// What `profiles status -type enrollment` prints.
public struct EnrollmentStatus: Sendable, Equatable {
    /// Apple assigned this Mac to an organization, and it was set up that way.
    public var isAutomated: Bool?
    public var isEnrolled: Bool?

    public init(output: String) {
        func answer(_ label: String) -> Bool? {
            for line in output.split(separator: "\n") {
                guard let range = line.range(of: label, options: .caseInsensitive) else { continue }
                // "Yes (User Approved)" is a yes too.
                let word = line[range.upperBound...].trimmingCharacters(in: .whitespaces).lowercased()
                return word.hasPrefix("yes") ? true : word.hasPrefix("no") ? false : nil
            }
            return nil
        }
        isAutomated = answer("Enrolled via DEP:")
        isEnrolled = answer("MDM enrollment:")
    }
}

/// Files that enrollment leaves in `/var/db/ConfigurationProfiles/Settings`. What they mean is
/// known from administrators' forums and not from Apple, so they only ever raise a suspicion.
public enum EnrollmentTraces {
    static let telling: Set<String> = [".cloudConfigRecordFound", ".cloudConfigHasActivationRecord", ".cloudConfigProfileInstalled"]

    public static func count(in names: [String]) -> Int { names.filter(telling.contains).count }
}

/// Lines of `/etc/hosts` that keep this Mac from asking Apple whether it belongs to an organization.
public enum HostsFile {
    static let appleServers: Set<String> = [
        "iprofiles.apple.com", "mdmenrollment.apple.com", "deviceenrollment.apple.com", "albert.apple.com", "gdmf.apple.com",
    ]

    public static func blockedServers(in text: String) -> Set<String> {
        var found: Set<String> = []
        for line in text.split(whereSeparator: \.isNewline) {
            let words = line.prefix { $0 != "#" }.split(whereSeparator: \.isWhitespace)
            for name in words.dropFirst() { found.insert(name.lowercased()) }
        }
        return found.intersection(appleServers)
    }
}

/// One-line answers of small tools. `nil` when the answer is none of the known ones.
public enum ToolAnswer {
    /// `fdesetup status`
    public static func fileVault(_ output: String) -> Bool? {
        output.contains("FileVault is On") ? true : output.contains("FileVault is Off") ? false : nil
    }

    /// `csrutil status`. A custom configuration has protections switched off.
    public static func systemIntegrity(_ output: String) -> Bool? {
        guard let range = output.range(of: "status: ") else { return nil }
        let answer = output[range.upperBound...]
        if answer.hasPrefix("enabled") { return !output.contains("Custom Configuration") }
        return answer.hasPrefix("disabled") || output.contains("Custom Configuration") ? false : nil
    }

    /// `dscl . -list /Users UniqueID`: the accounts of people start at 501.
    public static func accounts(_ output: String) -> Int? {
        let ids = output.split(separator: "\n").compactMap { line -> Int? in
            let words = line.split(whereSeparator: \.isWhitespace)
            guard words.count >= 2, let last = words.last else { return nil }
            return Int(last)
        }
        return ids.isEmpty ? nil : ids.filter { $0 >= 501 }.count
    }
}
