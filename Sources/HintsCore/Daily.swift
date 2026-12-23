import Foundation

public struct DailyCard: Identifiable, Codable, Hashable, Sendable {
    public let card: SongCard
    public let mood: String           // the only clue: never the decade or the genre
    public let decade: Int            // 1990
    public let genre: String
    public let decadeOptions: [Int]   // 4, in order
    public let genreOptions: [String] // 4

    public var id: String { card.id }

    public init(card: SongCard, mood: String, decade: Int, genre: String, decadeOptions: [Int], genreOptions: [String]) {
        self.card = card
        self.mood = mood
        self.decade = decade
        self.genre = genre
        self.decadeOptions = decadeOptions
        self.genreOptions = genreOptions
    }
}

public struct DailySet: Codable, Hashable, Sendable {
    public let day: String
    public let cards: [DailyCard]

    public init(day: String, cards: [DailyCard]) {
        self.day = day
        self.cards = cards
    }
}

public struct DailyGuess: Codable, Hashable, Sendable {
    public let decadeRight: Bool
    public let genreRight: Bool

    public init(decadeRight: Bool, genreRight: Bool) {
        self.decadeRight = decadeRight
        self.genreRight = genreRight
    }

    public init(decade: Int, genre: String, for card: DailyCard) {
        self.init(decadeRight: decade == card.decade, genreRight: genre == card.genre)
    }
}

public enum DailyScore {
    public static func total(_ guesses: [DailyGuess]) -> Int {
        guesses.reduce(0) { $0 + ($1.decadeRight ? 1 : 0) + ($1.genreRight ? 1 : 0) }
    }

    /// Emoji grid with no spoilers.
    /// - Parameter streak: "7 days" in the user's language. Nil leaves the line out.
    public static func shareText(day: String, guesses: [DailyGuess], streak: String?) -> String {
        func row(_ isRight: (DailyGuess) -> Bool) -> String {
            guesses.map { isRight($0) ? "🟩" : "⬛️" }.joined()
        }
        var lines = [
            "hints. Daily Blind \(day)",
            "\(total(guesses))/\(guesses.count * 2)",
            "📅 " + row(\.decadeRight),
            "🎸 " + row(\.genreRight),
        ]
        if let streak { lines.append("🔥 " + streak) }
        return lines.joined(separator: "\n")
    }

    /// Days in a row, ending today. Before today's game is played, yesterday's streak still counts.
    public static func streak(days: Set<String>, now: Date) -> Int {
        var offset = days.contains(DayKey.make(now)) ? 0 : 1
        var count = 0
        while days.contains(DayKey.daysBefore(offset, now)) {
            count += 1
            offset += 1
        }
        return count
    }
}

/// What the proxy sends: the songs to look up, and the options to show.
public struct DailyRounds: Codable, Hashable, Sendable {
    public struct Song: Codable, Hashable, Sendable {
        public let title: String
        public let artist: String
        public let tags: [String]
        public let listeners: Int?
    }

    public struct Round: Codable, Hashable, Sendable {
        public let genre: String
        public let mood: String
        public let genreOptions: [String]
        public let decadeOffset: Int      // where the right decade sits among the 4
        public let songs: [Song]          // the first one Apple has is played
    }

    public let day: String
    public let rounds: [Round]
}

/// Turns the rounds into 5 cards. Everyone searches the US catalog, so everyone gets the same ones.
public enum DailyBuilder {
    public enum Failure: Error { case notEnoughSongs }

    static let decades = Array(stride(from: 1950, through: 2020, by: 10))

    public static func build(
        _ daily: DailyRounds, search: @Sendable (_ title: String, _ artist: String) async throws -> [ResolvedTrack]
    ) async throws -> DailySet {
        var cards: [DailyCard] = []
        for round in daily.rounds where cards.count < 5 {
            for song in round.songs {
                // A failed search ends the build: skipping the song would give this player a different game.
                let found = try await search(song.title, song.artist)
                guard let track = original(found, title: song.title, artist: song.artist),
                      let year = track.releaseYear, let options = decadeOptions(year / 10 * 10, offset: round.decadeOffset)
                else { continue }
                let card = SongCard(
                    id: track.id, title: track.title, artist: track.artist, album: track.album, releaseYear: year,
                    tags: song.tags, listeners: song.listeners, artworkURL: track.artworkURL,
                    previewURL: track.previewURL, appleMusicURL: track.appleMusicURL, source: .daily
                )
                cards.append(DailyCard(
                    card: card, mood: round.mood, decade: year / 10 * 10, genre: round.genre,
                    decadeOptions: options, genreOptions: round.genreOptions
                ))
                break
            }
        }
        guard cards.count == 5 else { throw Failure.notEnoughSongs }
        return DailySet(day: daily.day, cards: cards)
    }

    /// 4 decades in a row that hold the answer.
    static func decadeOptions(_ answer: Int, offset: Int) -> [Int]? {
        guard let index = decades.firstIndex(of: answer) else { return nil }
        let first = max(0, min(decades.count - 4, index - offset))
        return Array(decades[first..<first + 4])
    }

    /// The oldest release that isn't a reissue: those carry the wrong year, and would make a right guess wrong.
    static func original(_ tracks: [ResolvedTrack], title: String, artist: String) -> ResolvedTrack? {
        let reissues = ["remaster", "deluxe", "anniversary", "greatest", "best of", "collection", "essential",
                        "anthology", "live", "remix", "edition", "soundtrack", "hits", "version"]
        return tracks
            .filter { track in
                let text = ArtistKey.make("\(track.title) \(track.album ?? "")")
                return track.previewURL != nil && track.releaseYear != nil
                    && ArtistKey.make(track.artist) == ArtistKey.make(artist)
                    && ArtistKey.make(track.title).hasPrefix(ArtistKey.make(title))
                    && !reissues.contains { text.contains($0) }
            }
            .min { ($0.releaseYear ?? 0, $0.id) < ($1.releaseYear ?? 0, $1.id) }
    }
}
