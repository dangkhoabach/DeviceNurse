import AVFoundation
import DeviceNurseCore
import DeviceNurseReaders
import os

/// Plays through one device of this Mac, whatever the sound of other apps goes to. The volume is
/// the one that is set: the app never changes it.
actor SoundPlayer {
    enum Side: Hashable { case left, right, both }

    private var engine: AVAudioEngine?
    private static let rate = 48_000.0

    /// Returns when the sound is over, or was stopped.
    func play(left: [Float], right: [Float], rate: Double = rate, on device: SoundDevice?) async {
        stop()
        engine = begin(left, right, rate, device)
        let mine = engine
        try? await Task.sleep(for: .seconds(Double(left.count) / rate + 0.2))
        if engine === mine { stop() }
    }

    private func begin(_ left: [Float], _ right: [Float], _ rate: Double, _ device: SoundDevice?) -> AVAudioEngine? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(left.count)), let channels = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(left.count)
        left.withUnsafeBufferPointer { channels[0].update(from: $0.baseAddress!, count: left.count) }
        right.withUnsafeBufferPointer { channels[1].update(from: $0.baseAddress!, count: right.count) }
        let engine = AVAudioEngine(), player = AVAudioPlayerNode()
        if let device { engine.outputNode.use(device) }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        guard (try? engine.start()) != nil else { return nil }
        player.scheduleBuffer(buffer)
        player.play()
        return engine
    }

    func sweep(_ side: Side, on device: SoundDevice?) async {
        let sound = SoundCheck.sweep(sampleRate: Self.rate), silence = [Float](repeating: 0, count: sound.count)
        await play(left: side == .right ? silence : sound, right: side == .left ? silence : sound, on: device)
    }

    func stop() {
        engine?.stop()
        engine = nil
    }
}

/// Records from the microphone of this Mac into memory. Nothing is written to a file.
actor SoundRecorder {
    struct Recording: Sendable {
        var samples: [Float]
        var rate: Double
    }

    /// How loud it is now, from 0 to 1.
    nonisolated let level = OSAllocatedUnfairLock(initialState: Float(0))
    private let samples = OSAllocatedUnfairLock(initialState: [Float]())

    func record(seconds: Double) async -> Recording? {
        let engine = AVAudioEngine(), input = engine.inputNode
        if let microphone = SoundDevice.first(.microphone) { input.use(microphone) }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return nil }
        samples.withLock { $0 = [] }
        input.installTap(onBus: 0, bufferSize: 2_048, format: format) { [samples, level] buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let new = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            samples.withLock { $0 += new }
            level.withLock { $0 = new.reduce(0) { max($0, abs($1)) } }
        }
        defer {
            input.removeTap(onBus: 0)
            engine.stop()
            level.withLock { $0 = 0 }
        }
        guard (try? engine.start()) != nil else { return nil }
        try? await Task.sleep(for: .seconds(seconds))
        return Recording(samples: samples.withLock { $0 }, rate: format.sampleRate)
    }
}

private extension AVAudioIONode {
    func use(_ device: SoundDevice) {
        guard let audioUnit else { return }
        var id = device.id
        AudioUnitSetProperty(audioUnit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
    }
}
