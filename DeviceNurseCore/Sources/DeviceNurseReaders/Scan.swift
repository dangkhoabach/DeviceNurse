import DeviceNurseCore
import Foundation
import os

/// Reads everything about this Mac that needs nobody's help.
public enum Scan {
    static let signposter = OSSignposter(subsystem: "com.dangkhoabach.devicenurse", category: "scan")

    /// The lines of one group after another, each group as soon as it is read. The locks wait for
    /// nothing but themselves.
    public static func run() -> AsyncStream<(CheckGroup, [Line])> {
        AsyncStream { stream in
            let work = Task {
                let locks = Task { await SystemProfiler.read(SystemProfiler.locks) }
                let rest = Task { await SystemProfiler.read(SystemProfiler.rest) }
                await withTaskGroup(of: (CheckGroup, [Line]).self) { tasks in
                    for group in CheckGroup.allCases {
                        tasks.addTask { (group, await read(group, locks: locks, rest: rest)) }
                    }
                    for await result in tasks { stream.yield(result) }
                }
                stream.finish()
            }
            stream.onTermination = { _ in work.cancel() }
        }
    }

    private static func read(_ group: CheckGroup, locks: Task<SystemProfile?, Never>, rest: Task<SystemProfile?, Never>) async -> [Line] {
        let interval = signposter.beginInterval("read", id: signposter.makeSignpostID(), "\(group.rawValue, privacy: .public)")
        defer { signposter.endInterval("read", interval) }
        switch group {
        case .locks:
            return await LocksReader.read(await locks.value)
        case .identity:
            let (locks, rest) = await (locks.value, rest.value)
            return await offMain { IdentityReader.read(locks: locks, rest: rest) }
        case .battery:
            let profile = await rest.value
            return await offMain { BatteryReader.read(profile) }
        case .storage:
            let profile = await rest.value
            return await offMain { StorageReader.read(profile) }
        case .screen:
            return await ScreenReader.read()
        case .keyboard:
            return await offMain { KeyboardReader.read() }
        case .sound:
            return await offMain { SoundReader.read() }
        case .connections:
            let profile = await rest.value
            return await offMain { ConnectionsReader.read(profile) }
        case .sensors:
            return await offMain { SensorsReader.read() }
        case .incidents:
            return await IncidentsReader.read().lines(at: .now)
        case .body:
            return await offMain {
                func toTry(_ isThere: Bool) -> Reading { isThere && !Mac.isVirtual ? .unreadable(.notTried) : .notApplicable }
                return [Line(.bodyCase, toTry(true)), Line(.bodyHinge, toTry(Mac.isLaptop)), Line(.bodyScrews, toTry(true)),
                        Line(.bodyCoating, toTry(Mac.isLaptop || Mac.hasOwnScreen)), Line(.bodyStory, toTry(true))]
            }
        // Nothing here can be read: it takes work.
        case .load:
            return [CheckID.loadProcessor, .loadGraphics, .loadDrive].map { Line($0, .unreadable(.notTried)) }
        }
    }
}
