import Foundation
import HintsCore

// The words for what HintsCore finds. Everything here is in Localizable.xcstrings.

extension Clue {
    var text: String {
        switch self {
        case .vibe(let tags, let decade):
            (tags + [decade.map(Decade.name)].compactMap(\.self)).joined(separator: " · ").capitalizedFirst
        case .similar(let artist, isLiked: true): String(localized: "Similar to \(artist), which you liked")
        case .similar(let artist, isLiked: false): String(localized: "Similar to \(artist), one of your picks")
        case .fewerListeners(let limit) where limit <= 50_000: String(localized: "A hidden gem: under \(limit / 1_000)k listeners")
        case .fewerListeners(let limit): String(localized: "Still a secret: under \(limit / 1_000)k listeners")
        case .millionsOfListeners(let millions): String(localized: "A fan favourite: \(millions)M+ listeners")
        case .country(let name): String(localized: "From \(name)")
        case .mystery: String(localized: "A complete mystery: trust your ears")
        }
    }

    var symbol: String {
        switch self {
        case .similar: "person.2.fill"
        case .country: "globe"
        case .fewerListeners, .millionsOfListeners: "chart.bar.fill"
        case .vibe, .mystery: "sparkles"
        }
    }
}

extension Reason {
    var text: String {
        switch self {
        case .daily: String(localized: "Today's Daily Blind, the same for everyone")
        case .mood: String(localized: "From the mood you picked")
        case .taste: String(localized: "Picked for your taste")
        case .exploration(let tag?): String(localized: "Something new in \(tag)")
        case .exploration(nil): String(localized: "Something new")
        case .artists(let names, let areLiked):
            switch (names.count > 1, areLiked) {
            case (true, true): String(localized: "Because you liked \(names[0]) and \(names[1])")
            case (true, false): String(localized: "Because you picked \(names[0]) and \(names[1])")
            case (false, true): String(localized: "Because you liked \(names[0])")
            case (false, false): String(localized: "Because you picked \(names[0])")
            }
        }
    }
}

extension DailyScore {
    static func localizedShareText(day: String, guesses: [DailyGuess], streak: Int) -> String {
        shareText(day: day, guesses: guesses, streak: streak > 1 ? String(localized: "\(streak) days") : nil)
    }
}

enum Decade {
    /// "1990s". Italian writes "anni '90" but "anni 2010", so the two centuries have their own texts.
    static func name(_ decade: Int) -> String {
        if (1910..<2000).contains(decade) {
            let short = String(decade % 100)
            return String(localized: "19\(short)s", comment: "A decade of the 1900s: 90 makes 1990s")
        }
        let year = String(decade)
        return String(localized: "\(year)s", comment: "A decade: 2010 makes 2010s")
    }
}

extension MusicService {
    var localizedName: String { self == .other ? String(localized: "Something else") : name }
}

// These texts come from moods.json and from the proxy, so Xcode can't find them in the code.
// scripts/check_strings.py makes sure each one is in the catalog. A missing one shows in English.

extension MoodDeck {
    var localizedTitle: String { String(localized: String.LocalizationValue(title)) }
    var localizedSubtitle: String { String(localized: String.LocalizationValue(subtitle)) }
}

extension DailyCard {
    var localizedMood: String { String(localized: String.LocalizationValue(mood)) }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
