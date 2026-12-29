import DeviceNurseCore
import Foundation
import IOKit

/// The internal drive. An external one is not part of the Mac that is being checked.
enum StorageReader {
    static func read(_ profile: SystemProfile?) -> [Line] {
        let drive = InternalDrive.read()
        var volume = statfs()
        let hasVolume = statfs("/System/Volumes/Data", &volume) == 0 || statfs("/", &volume) == 0
        let virtualDrive: Reading? = Mac.isVirtual ? .notApplicable : nil
        return [
            Line(.driveModel, virtualDrive ?? Reading(drive?.name)),
            Line(.driveSize, Reading(drive?.bytes)),
            Line(.driveFree, Reading(hasVolume ? Double(volume.f_bavail) * Double(volume.f_bsize) : nil)),
            Line(.driveSMART, virtualDrive ?? Reading(profile?.driveSMART)),
        ] + (drive?.log?.lines ?? NVMeHealthLog.lines(virtualDrive ?? .unreadable(drive?.isBusy == true ? .busy : .missing)))
    }
}
