@testable import DeviceNurseCore
import Foundation
import Testing

struct KeyboardTests {
    /// Keys lie side by side without a gap or an overlap, and every row is as wide as the others.
    @Test(arguments: KeyboardMap.Shape.allCases)
    func theKeysFillTheKeyboard(shape: KeyboardMap.Shape) {
        let map = KeyboardMap(shape)
        for row in 1..<Int(KeyboardMap.height) {
            let keys = map.keys.filter { Int($0.y) == row && $0.y == Double(row) }.sorted { $0.x < $1.x }
            for (key, next) in zip(keys, keys.dropFirst()) { #expect(abs(key.x + key.width - next.x) < 0.001, "\(shape) row \(row), after \(key.label)") }
            #expect(abs((keys.last.map { $0.x + $0.width } ?? 0) - KeyboardMap.width) < 0.001, "\(shape) row \(row)")
        }
        // Only the tall Return key is there twice.
        let codes = map.keys.map { $0.codes[0] }
        #expect(codes.count - Set(codes).count == (shape == .ansi ? 0 : 1))
        #expect(map.needed.count == [.ansi: 65, .iso: 66, .jis: 67][shape])
        #expect(map.needed.isDisjoint(with: [122, 111]))
    }

    @Test func everyKeyHasToAnswer() {
        var log = KeyLog(KeyboardMap(.ansi))
        for (index, code) in log.map.needed.sorted().enumerated() {
            #expect(!log.isComplete)
            log.press(code, at: Double(index)); log.release(code)
        }
        #expect(log.isComplete)
        #expect(log.lines == [Line(.keysAnswered, .text("65/65")), Line(.faultyKeys, .number(0))])
    }

    @Test func aKeyThatTypesTwiceIsFound() {
        var log = KeyLog(KeyboardMap(.ansi))
        log.press(0, at: 1); log.release(0); log.press(0, at: 1.02); log.release(0)
        // A quick hand, and a key that is held.
        log.press(1, at: 2); log.release(1); log.press(1, at: 2.07)
        log.press(1, at: 2.09, isRepeat: true)
        #expect(log.doubled == [0])
        #expect(log.faulty == [0])
    }

    @Test func aKeyThatStaysDownIsFound() {
        var log = KeyLog(KeyboardMap(.ansi))
        log.press(56, at: 0)
        for code in 0..<4 { log.press(code, at: Double(code + 1)); log.release(code) }
        #expect(log.stuck.isEmpty)
        log.press(5, at: 9); log.release(5)
        #expect(log.stuck == [56])
        log.release(56)
        #expect(log.stuck.isEmpty)
    }

    @Test func aKeyOfTheTopRowMayComeAsAMediaKey() {
        var log = KeyLog(KeyboardMap(.ansi))
        let f1 = log.map.keys.first { $0.label == "F1" }!
        #expect(!log.hasAnswered(f1))
        log.press(KeyboardMap.media(3), at: 0)
        #expect(log.hasAnswered(f1))
    }
}

struct TouchGridTests {
    @Test func aFingerOverTheWholePadFillsIt() {
        var grid = TouchGrid()
        for row in 0..<TouchGrid.rows {
            let y = (Double(row) + 0.5) / Double(TouchGrid.rows)
            grid.touch(from: (0, y), to: (1, y))
        }
        #expect(grid.percent == 100 && grid.isComplete)
    }

    @Test func aDeadCornerIsNotEnough() {
        var grid = TouchGrid()
        for x in 0..<TouchGrid.columns { for y in 0..<TouchGrid.rows where x > 1 || y > 1 { grid.touch((Double(x) + 0.5) / Double(TouchGrid.columns), (Double(y) + 0.5) / Double(TouchGrid.rows)) } }
        #expect(grid.touched.count == 56)
        #expect(!grid.isComplete)
        grid.touch(-0.1, 0.5); grid.touch(0.5, 1.1)
        #expect(grid.touched.count == 56)
    }
}

struct CameraTests {
    private func log(_ frames: Int, _ points: (Int) -> [UInt8]) -> FrameLog {
        var log = FrameLog()
        for frame in 0..<frames { log.add(points(frame), at: Double(frame) / 30) }
        return log
    }

    @Test func aLivePictureIsFine() { #expect(log(60) { [100, 120, UInt8(130 + $0 % 3)] }.isFine) }
    @Test func aBlackPictureIsNot() {
        let log = log(90) { [0, 1, UInt8($0 % 3)] }
        #expect(log.isBlack && !log.isFrozen && !log.isFine)
    }
    @Test func aPictureThatStandsStillIsNot() {
        let log = log(90) { $0 < 20 ? [100, UInt8($0), 90] : [100, 20, 90] }
        #expect(log.isFrozen && !log.isFine)
    }
    @Test func aFewPicturesAreTooFew() { #expect(!log(10) { [100, UInt8($0)] }.isFine) }
}

struct FrameRateTests {
    @Test func oneLatePictureChangesNothing() {
        var times = (0..<360).map { Double($0) / 120 }
        for index in 200..<360 { times[index] += 0.05 }
        let rate = FrameRate.measured(times)
        #expect(abs((rate ?? 0) - 120) < 0.01)
        #expect(FrameRate.reaches(120, rate ?? 0) && !FrameRate.reaches(120, 60) && FrameRate.reaches(60, 59.94))
        #expect(FrameRate.measured([0, 0.1]) == nil)
    }
}

/// No speaker and no microphone: the room, the speakers and what is wrong with them are made up here.
struct SoundCheckTests {
    static let rate = 48_000.0

    /// The same noise in every run.
    struct Noise: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    /// What the microphone would hear: both speakers with an echo, late by `delay`, in a room as loud as `noise`.
    static func recording(left: Float = 0.05, right: Float = 0.05, delay: Double = 0.18, noise: Float, seed: UInt64) -> [Float] {
        let signal = SoundCheck.signal(sampleRate: rate), late = Int(delay * rate), echo = Int(0.013 * rate)
        var random = Noise(state: seed), hum: Float = 0
        return signal.left.indices.map { index in
            func mixed(_ index: Int) -> Float { index < 0 ? 0 : signal.left[index] * left + signal.right[index] * right }
            // Rooms are louder in the low tones.
            hum = hum * 0.9 + Float.random(in: -1...1, using: &random) * 0.1
            return mixed(index - late) + mixed(index - late - echo) * 0.4 + (hum * 3 + Float.random(in: -0.3...0.3, using: &random)) * noise
        }
    }

    static func judge(_ recording: [Float]) -> SoundCheck.Finding { SoundCheck.judge(recording, sampleRate: rate) }

    /// Ten times each, in a quiet room and in a loud one, and with different delays.
    @Test(arguments: [Float(0.001), 0.01], 1...10 as ClosedRange<UInt64>)
    func silentAndSoundSpeakersAreToldApart(noise: Float, seed: UInt64) {
        let delay = Double(seed) * 0.13
        #expect(Self.judge(Self.recording(delay: delay, noise: noise, seed: seed)) == .fine)
        #expect(Self.judge(Self.recording(left: 0, delay: delay, noise: noise, seed: seed)) == .leftSilent)
        #expect(Self.judge(Self.recording(right: 0, delay: delay, noise: noise, seed: seed)) == .rightSilent)
    }

    @Test func aMicrophoneWithoutAnythingIsSilent() {
        #expect(Self.judge([Float](repeating: 0, count: Int(SoundCheck.duration * Self.rate))) == .microphoneSilent)
    }

    /// A Mac that is muted, or a room too loud to hear it in: no verdict, and above all no broken speaker.
    @Test func withoutToneThereIsNoVerdict() {
        for seed in 1...5 as ClosedRange<UInt64> {
            #expect(Self.judge(Self.recording(left: 0, right: 0, noise: 0.01, seed: seed)) == .unclear)
            #expect(Self.judge(Self.recording(left: 0.002, right: 0.002, noise: 0.3, seed: seed)) == .unclear)
        }
        #expect(Self.judge([0.1, -0.1]) == .unclear)
    }

    /// The left speaker has lost everything above 2 kHz.
    @Test func missingTonesOnOneSideAreFound() {
        var signal = Self.recording(right: 0.05, noise: 0.001, seed: 3)
        let first = SoundCheck.start(of: 9, 0) + 0.18, last = SoundCheck.start(of: 15, 0) + SoundCheck.toneLength + 0.2
        var random = Noise(state: 9)
        for index in Int(first * Self.rate)..<Int(last * Self.rate) { signal[index] = Float.random(in: -0.001...0.001, using: &random) }
        #expect(Self.judge(signal) == .leftIncomplete)
    }

    @Test func theSweepStaysInRangeAndStartsSoftly() {
        let sweep = SoundCheck.sweep(sampleRate: Self.rate)
        #expect(sweep.count == 192_000)
        #expect(sweep.allSatisfy { abs($0) <= 0.3 } && sweep.contains { abs($0) > 0.29 })
        #expect(abs(sweep[0]) < 0.001 && abs(sweep.last ?? 1) < 0.01)
    }
}
