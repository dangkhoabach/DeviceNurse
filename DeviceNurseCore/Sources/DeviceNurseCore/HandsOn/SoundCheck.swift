import Foundation

/// Lets the Mac listen to itself: tones from the left speaker, then from the right, recorded by its
/// own microphone and held against the silence before them.
///
/// It only says what it can be certain of. A speaker that rattles a little is for a person to hear.
public enum SoundCheck {
    public enum Finding: String, Sendable, Codable, CaseIterable {
        case fine
        case leftSilent, rightSilent
        /// A stretch of tones is missing on one side only, where the other side has it.
        case leftIncomplete, rightIncomplete
        /// The microphone gave nothing at all, not even the noise of the room.
        case microphoneSilent
        /// Too quiet, or too much noise around, to say anything.
        case unclear
    }

    /// A third of an octave apart. Lower tones are too weak in a laptop to stand out in a room.
    static let tones: [Double] = [250, 315, 400, 500, 630, 800, 1_000, 1_250, 1_600, 2_000, 2_500, 3_150, 4_000, 5_000, 6_300, 8_000]
    /// The tones every speaker plays loud enough to be counted on.
    static let certain = 3..<14

    static let toneLength = 0.15, quiet = 0.9, pause = 0.5, longestDelay = 1.6
    static var sideLength: Double { toneLength * Double(tones.count) }
    /// Seconds to record from the moment the signal starts.
    public static var duration: Double { quiet + 2 * sideLength + pause + longestDelay }

    /// What each side plays. The first part is silence, for the room to be heard.
    public static func signal(sampleRate: Double) -> (left: [Float], right: [Float]) {
        var sides = [[Float]](repeating: [Float](repeating: 0, count: Int(duration * sampleRate)), count: 2)
        for side in 0...1 {
            for (index, frequency) in tones.enumerated() {
                let first = Int(start(of: index, side) * sampleRate), length = Int(toneLength * sampleRate)
                for step in 0..<length {
                    // Without a soft start and end every tone would begin with a click.
                    let edge = min(1, Double(min(step, length - step)) / (0.01 * sampleRate))
                    sides[side][first + step] = Float(sin(2 * .pi * frequency * Double(step) / sampleRate) * 0.35 * edge)
                }
            }
        }
        return (sides[0], sides[1])
    }

    static func start(of tone: Int, _ side: Int) -> Double { quiet + Double(side) * (sideLength + pause) + Double(tone) * toneLength }

    public static func judge(_ recording: [Float], sampleRate: Double) -> Finding {
        guard recording.contains(where: { abs($0) > 1e-6 }) else { return .microphoneSilent }
        let (left, right) = heard(recording, sampleRate: sampleRate)
        let counts = [left, right].map { side in certain.count { side[$0] } }
        let most = certain.count * 3 / 4
        if counts.allSatisfy({ $0 < most }) { return .unclear }
        if counts[0] <= 2 { return .leftSilent }
        if counts[1] <= 2 { return .rightSilent }
        if hasGap(left, where: right) { return .leftIncomplete }
        if hasGap(right, where: left) { return .rightIncomplete }
        return counts.allSatisfy { $0 >= most } ? .fine : .unclear
    }

    /// Three tones in a row, most of an octave: a single one can be lost to an echo.
    private static func hasGap(_ side: [Bool], where other: [Bool]) -> Bool {
        certain.dropLast(2).contains { first in (first..<first + 3).allSatisfy { !side[$0] && other[$0] } }
    }

    /// For each side, which tones stood out from the silence.
    static func heard(_ recording: [Float], sampleRate: Double) -> (left: [Bool], right: [Bool]) {
        let window = Int(toneLength * 0.8 * sampleRate)
        func power(_ frequency: Double, at time: Double) -> Double {
            let first = Int(time * sampleRate)
            guard first >= 0, first + window <= recording.count else { return 0 }
            return Self.power(of: frequency, in: recording[first..<first + window], sampleRate: sampleRate)
        }
        let room = tones.map { tone in stride(from: 0.0, to: quiet - toneLength, by: toneLength).map { power(tone, at: $0) }.max() ?? 0 }
        func ratio(_ tone: Int, _ side: Int, _ delay: Double) -> Double {
            power(tones[tone], at: start(of: tone, side) + delay + toneLength * 0.1) / max(room[tone], 1e-14)
        }
        // The recording begins before the sound does, and the sound leaves the Mac a little late, by an amount no app
        // is told. The delay where the tones fit best is the one: first roughly, with a few of them, then closely.
        func best(of delays: StrideThrough<Double>, tones chosen: [Int]) -> Double {
            func fit(_ delay: Double) -> Double { chosen.reduce(0) { $0 + log10(1 + ratio($1, 0, delay)) + log10(1 + ratio($1, 1, delay)) } }
            return delays.map { (delay: $0, fit: fit($0)) }.max { $0.fit < $1.fit }?.delay ?? 0
        }
        let rough = best(of: stride(from: 0, through: longestDelay - toneLength, by: 0.03), tones: [3, 5, 7, 9, 11, 13])
        let delay = best(of: stride(from: max(0, rough - 0.03), through: rough + 0.03, by: 0.01), tones: Array(tones.indices))
        // Ten times the power of the room, 10 dB.
        return (tones.indices.map { ratio($0, 0, delay) >= 10 }, tones.indices.map { ratio($0, 1, delay) >= 10 })
    }

    /// The power of one frequency (Goertzel): all that is needed of a spectrum here.
    private static func power(of frequency: Double, in samples: ArraySlice<Float>, sampleRate: Double) -> Double {
        let factor = 2 * cos(2 * .pi * frequency / sampleRate)
        var last = 0.0, before = 0.0
        samples.withUnsafeBufferPointer { samples in
            for sample in samples {
                let next = Double(sample) + factor * last - before
                before = last
                last = next
            }
        }
        return (last * last + before * before - factor * last * before) / Double(samples.count * samples.count)
    }

    /// From a deep hum to a high whistle, for a person to listen to.
    public static func sweep(sampleRate: Double, seconds: Double = 4) -> [Float] {
        let low = 100.0, high = 10_000.0, growth = log(high / low), count = Int(seconds * sampleRate)
        return (0..<count).map { step in
            let part = Double(step) / Double(count), edge = min(1, Double(min(step, count - step)) / (0.05 * sampleRate))
            return Float(sin(2 * .pi * low * seconds / growth * (exp(part * growth) - 1)) * 0.3 * edge)
        }
    }
}
