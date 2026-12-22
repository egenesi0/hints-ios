import Foundation

/// A past swipe, as the engine sees it. The app maps its SwiftData records to this.
public struct HistoryEntry: Sendable, Hashable {
    public let songID: String
    public let title: String
    public let artist: String
    public let direction: SwipeDirection
    public let tags: [String]
    public let swipedAt: Date
    public let snoozedUntil: Date?

    public var artistKey: String { ArtistKey.make(artist) }

    public init(
        songID: String, title: String, artist: String, direction: SwipeDirection,
        tags: [String] = [], swipedAt: Date, snoozedUntil: Date? = nil
    ) {
        self.songID = songID
        self.title = title
        self.artist = artist
        self.direction = direction
        self.tags = tags
        self.swipedAt = swipedAt
        self.snoozedUntil = snoozedUntil
    }

    /// Likes and passes hide a song for good. A snooze hides it until its date.
    public func hidesSong(at now: Date) -> Bool {
        direction != .up || (snoozedUntil ?? .distantPast) > now
    }
}

public enum Dedup {
    /// Splits records into the latest per key, and the older duplicates to delete.
    public static func latest<Record, Key: Hashable>(
        _ records: [Record], key: (Record) -> Key, date: (Record) -> Date
    ) -> (kept: [Record], duplicates: [Record]) {
        var seen = Set<Key>()
        var kept: [Record] = []
        var duplicates: [Record] = []
        for record in records.sorted(by: { date($0) > date($1) }) {
            if seen.insert(key(record)).inserted { kept.append(record) } else { duplicates.append(record) }
        }
        return (kept, duplicates)
    }
}
