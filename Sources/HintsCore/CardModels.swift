import Foundation

public enum CardSource: String, Codable, Sendable { case similar, mood, daily, exploration }

/// One song in the app. Built from music data, never written by hand.
public struct SongCard: Identifiable, Codable, Hashable, Sendable {
    public let id: String             // Apple catalog song ID
    public let title: String
    public let artist: String
    public let artistKey: String      // see ArtistKey
    public let album: String?
    public let releaseYear: Int?
    public let tags: [String]         // the artist's top Last.fm tags, lowercased, max 5
    public let listeners: Int?
    public let country: String?
    public let artworkURL: URL?
    public let previewURL: URL?
    public let appleMusicURL: URL?
    public var reasons: [String]      // seed artist names that caused this card
    public var clues: [String]        // built by ClueBuilder, 1...3 items
    public var source: CardSource

    public init(
        id: String, title: String, artist: String, album: String? = nil, releaseYear: Int? = nil,
        tags: [String] = [], listeners: Int? = nil, country: String? = nil,
        artworkURL: URL? = nil, previewURL: URL? = nil, appleMusicURL: URL? = nil,
        reasons: [String] = [], clues: [String] = [], source: CardSource = .similar
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.artistKey = ArtistKey.make(artist)
        self.album = album
        self.releaseYear = releaseYear
        self.tags = tags
        self.listeners = listeners
        self.country = country
        self.artworkURL = artworkURL
        self.previewURL = previewURL
        self.appleMusicURL = appleMusicURL
        self.reasons = reasons
        self.clues = clues
        self.source = source
    }
}

/// A mood is only a name and some tags. Its cards come from the engine.
public struct MoodDeck: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let tags: [String]
    public let accentHex: String
    public let iconName: String
}

public enum ArtistKey {
    /// "  Beyoncé " and "beyonce" are the same artist.
    public static func make(_ name: String) -> String {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}

/// Everyone's day changes at the same moment, so days are counted in UTC.
public enum DayKey {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    /// "2026-12-22"
    public static func make(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func padded(_ number: Int?) -> String {
            let text = String(number ?? 0)
            return text.count < 2 ? "0" + text : text
        }
        return "\(parts.year ?? 0)-\(padded(parts.month))-\(padded(parts.day))"
    }

    public static func daysBefore(_ days: Int, _ date: Date) -> String {
        make(calendar.date(byAdding: .day, value: -days, to: date) ?? date)
    }

    public static func nextDay(after date: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
    }
}
