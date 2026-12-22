/// The three things a user can do with a card.
public enum SwipeDirection: String, Codable, Sendable {
    case right  // like
    case left   // pass
    case up     // snooze
}

/// What the ranking needs to know about a past swipe. The app maps its SwiftData records to this.
public struct Swipe: Sendable {
    public let direction: SwipeDirection
    public let tags: [String]

    public init(_ direction: SwipeDirection, tags: [String]) {
        self.direction = direction
        self.tags = tags
    }
}

public enum Ranking {
    /// How much the user likes each tag. Snoozing never changes taste.
    public static func tagWeights(_ history: [Swipe]) -> [String: Double] {
        var weights: [String: Double] = [:]
        for swipe in history {
            let change: Double = switch swipe.direction {
            case .right: 1.5
            case .left: -2
            case .up: 0
            }
            guard change != 0 else { continue }
            for tag in swipe.tags {
                weights[tag, default: 0] += change
            }
        }
        return weights
    }

    /// Higher means shown sooner. `day` (like "2026-12-22") keeps the order fresh but stable all day.
    public static func score(
        songID: String,
        tags: [String],
        artistScore: Double,
        weights: [String: Double],
        day: String
    ) -> Double {
        let tagScore = tags.reduce(0) { $0 + (weights[$1] ?? 0) }
        return artistScore * 2 + tagScore * 0.5 + jitter("\(day):\(songID)")
    }

    /// 0 ..< 0.1, the same on every launch and device. Swift's own `hashValue` changes on each launch.
    static func jitter(_ key: String) -> Double {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325 // FNV-1a
        for byte in key.utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        hash ^= hash >> 32
        return Double(hash % 1000) / 10_000
    }
}
