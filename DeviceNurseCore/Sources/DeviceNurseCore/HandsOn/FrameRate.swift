/// How many pictures a second a screen really shows, from the moments it showed them.
public enum FrameRate {
    /// The middle of all gaps, so that one late picture does not pull it down.
    public static func measured(_ times: [Double]) -> Double? {
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }.filter { $0 > 0 }.sorted()
        guard gaps.count >= 30 else { return nil }
        return 1 / gaps[gaps.count / 2]
    }

    /// Within three in a hundred: 59.94 is sold as 60.
    public static func reaches(_ promised: Double, _ measured: Double) -> Bool { measured >= promised * 0.97 }
}
