import AudioToolbox
import DeviceNurseCore

/// A speaker, a microphone or headphones on the Mac's own sockets, as Core Audio lists them.
public struct SoundDevice: Sendable, Equatable {
    public enum Kind: Sendable { case speakers, headphones, microphone }

    public let id: AudioObjectID
    public let kind: Kind

    /// The devices that are part of this Mac, and headphones on its own jack.
    public static func builtIn() -> [SoundDevice] {
        var address = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.filter { number($0, kAudioDevicePropertyTransportType) == kAudioDeviceTransportTypeBuiltIn }.compactMap { id in
            switch number(id, kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput) {
            case code("ispk"): return SoundDevice(id: id, kind: .speakers)
            case code("hdpn"): return SoundDevice(id: id, kind: .headphones)
            default: break
            }
            return number(id, kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeInput) == code("imic") ? SoundDevice(id: id, kind: .microphone) : nil
        }
    }

    public static func first(_ kind: Kind) -> SoundDevice? { builtIn().first { $0.kind == kind } }

    /// From 0 to 1, and 0 when it is muted. The app never sets it.
    public var volume: Double {
        let scope = kind == .microphone ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput
        if Self.number(id, kAudioDevicePropertyMute, scope) == 1 { return 0 }
        // The one volume of all channels; the plain one is missing on speakers with several.
        var address = Self.address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope)
        var value: Float32 = 0, size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return 1 }
        return Double(value)
    }

    static func code(_ text: String) -> UInt32 { text.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func number(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var address = address(selector, scope), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectHasProperty(id, &address), AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }
}

enum SoundReader {
    static func read() -> [Line] {
        let kinds = SoundDevice.builtIn().map(\.kind), hasSpeakers = kinds.contains(.speakers), hasMicrophone = kinds.contains(.microphone)
        func toTry(_ isThere: Bool) -> Reading { isThere ? .unreadable(.notTried) : .notApplicable }
        return [
            Line(.speakers, toTry(hasSpeakers)),
            Line(.microphone, toTry(hasMicrophone)),
            Line(.soundMeasurement, toTry(hasSpeakers && hasMicrophone)),
            Line(.headphones, toTry(!Mac.isVirtual)),
            Line(.camera, toTry(Mac.isLaptop || Mac.hasOwnScreen)),
        ]
    }
}
