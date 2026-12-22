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
    public static func shareText(day: String, guesses: [DailyGuess], streak: Int) -> String {
        func row(_ isRight: (DailyGuess) -> Bool) -> String {
            guesses.map { isRight($0) ? "🟩" : "⬛️" }.joined()
        }
        var lines = [
            "hints. Daily Blind \(day)",
            "\(total(guesses))/\(guesses.count * 2)",
            "📅 " + row(\.decadeRight),
            "🎸 " + row(\.genreRight),
        ]
        if streak > 1 { lines.append("🔥 \(streak) days") }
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
