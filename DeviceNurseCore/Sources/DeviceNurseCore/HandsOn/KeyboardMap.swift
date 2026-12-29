/// Where the keys of a built-in keyboard are, in units of one letter key. A key is known by its
/// position, not by what is printed on it, so any language printed on the same shape works.
public struct KeyboardMap: Sendable, Equatable {
    public enum Shape: String, Sendable, Codable, CaseIterable { case ansi, iso, jis }

    public struct Key: Sendable, Equatable {
        /// What macOS calls it when it is pressed. Keys of the top row have more than one name.
        public let codes: [Int]
        public let label: String
        public let x, y, width, height: Double
        /// Keys macOS may keep for itself, so that no app sees them.
        public let isOptional: Bool
    }

    /// The keys with a picture on them arrive as media keys, which number from zero again.
    public static func media(_ code: Int) -> Int { 0x1000 + code }
    public static let width = 14.5, height = 6.0

    public let shape: Shape
    public let keys: [Key]

    public init(_ shape: Shape) {
        self.shape = shape
        var keys: [Key] = [], x = 0.0, y = 0.0
        func key(_ label: String, _ codes: Int..., width: Double = 1, optional: Bool = false) {
            keys.append(Key(codes: codes, label: label, x: x, y: y, width: width, height: 1, isOptional: optional))
            x += width
        }
        func row(_ labels: String, _ codes: [Int]) { for (label, code) in zip(labels, codes) { key(String(label), code) } }
        func next() { x = 0; y += 1 }

        key("esc", 53, width: 1.5)
        // Mission Control, Spotlight or Launchpad, Dictation and Focus; older keyboards have the backlight there.
        let top: [[Int]] = [[122, Self.media(3)], [120, Self.media(2)], [99, 160], [118, 177, 131], [96, 176, Self.media(22)], [97, 178, Self.media(21)],
                            [98, Self.media(18), Self.media(20)], [100, Self.media(16)], [101, Self.media(17), Self.media(19)],
                            [109, Self.media(7)], [103, Self.media(1)], [111, Self.media(0)]]
        for (index, codes) in top.enumerated() {
            keys.append(Key(codes: codes, label: "F\(index + 1)", x: x, y: y, width: 1, height: 1, isOptional: true))
            x += 1
        }

        next()
        let digits = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]
        switch shape {
        case .ansi: key("`", 50); row("1234567890-=", digits + [27, 24])
        case .iso: key("§", 10); row("1234567890-=", digits + [27, 24])
        case .jis: row("1234567890-^¥", digits + [27, 24, 93])
        }
        key("⌫", 51, width: 1.5)

        next()
        key("⇥", 48, width: 1.5)
        row("QWERTYUIOP", [12, 13, 14, 15, 17, 16, 32, 34, 31, 35])
        row(shape == .jis ? "@[" : "[]", [33, 30])
        if shape == .ansi { key("\\", 42) } else { key("⏎", 36) }

        next()
        if shape == .jis { key("⌃", 59, width: 1.75) } else { key("⇪", 57, width: 1.75) }
        row("ASDFGHJKL", [0, 1, 2, 3, 5, 4, 38, 40, 37])
        row(shape == .jis ? ";:" : ";'", [41, 39])
        if shape != .ansi { key(shape == .jis ? "]" : "\\", 42) }
        // The lower half of the tall Return key is the same key.
        key(shape == .ansi ? "⏎" : "", 36, width: shape == .ansi ? 1.75 : 0.75)

        next()
        switch shape {
        case .ansi: key("⇧", 56, width: 2.25)
        case .iso: key("⇧", 56, width: 1.25); key("`", 50)
        case .jis: key("⇧", 56, width: 1.75)
        }
        row("ZXCVBNM,./", [6, 7, 8, 9, 11, 45, 46, 43, 47, 44])
        if shape == .jis { key("_", 94) }
        key("⇧", 60, width: shape == .jis ? 1.75 : 2.25)

        next()
        if shape == .jis {
            key("⇪", 57); key("⌥", 58); key("⌘", 55, width: 1.25); key("英数", 102, width: 1.25)
            key("", 49, width: 3.5)
            key("かな", 104, width: 1.25); key("⌘", 54, width: 1.25); key("fn", 63)
        } else {
            key("fn", 63); key("⌃", 59); key("⌥", 58); key("⌘", 55, width: 1.25)
            key("", 49, width: 5)
            key("⌘", 54, width: 1.25); key("⌥", 61)
        }
        key("←", 123)
        keys.append(Key(codes: [126], label: "↑", x: x, y: y, width: 1, height: 0.5, isOptional: false))
        keys.append(Key(codes: [125], label: "↓", x: x, y: y + 0.5, width: 1, height: 0.5, isOptional: false))
        x += 1
        key("→", 124)
        self.keys = keys
    }

    /// The keys that have to answer, each once: the tall Return key is drawn in two parts.
    public var needed: Set<Int> { Set(keys.filter { !$0.isOptional }.map { $0.codes[0] }) }
}
