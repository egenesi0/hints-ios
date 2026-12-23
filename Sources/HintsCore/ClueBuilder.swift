import Foundation

/// What a clue says, without the words: the app writes it in the user's language.
public enum Clue: Codable, Hashable, Sendable {
    case vibe(tags: [String], decade: Int?)
    case similar(artist: String, isLiked: Bool)
    case fewerListeners(than: Int)
    case millionsOfListeners(Int)
    case country(String)
    /// For a card with hardly any data.
    case mystery
}

/// Why a song was picked, without the words.
public enum Reason: Hashable, Sendable {
    case daily, mood, taste
    case exploration(tag: String?)
    case artists([String], areLiked: Bool) // 1 or 2 names
}

/// Turns music data into short clues that never give away the artist or the title.
public enum ClueBuilder {
    /// - Parameter likedArtists: keys of artists the user liked. Other reasons are onboarding picks.
    public static func clues(for card: SongCard, likedArtists: Set<String>) -> [Clue] {
        let clues = [vibe(card), connection(card, likedArtists: likedArtists), scale(card)]
            .compactMap(\.self)
            .filter { !givesAway($0, card) }
        // Every card needs something to show, even when its data is thin.
        return clues.isEmpty ? [.mystery] : clues
    }

    public static func why(_ card: SongCard, likedArtists: Set<String>) -> Reason {
        switch card.source {
        case .daily: return .daily
        case .mood: return .mood
        case .exploration: return .exploration(tag: card.tags.first)
        case .similar:
            let names = Array(card.reasons.prefix(2))
            guard !names.isEmpty else { return .taste }
            return .artists(names, areLiked: names.allSatisfy { likedArtists.contains(ArtistKey.make($0)) })
        }
    }

    /// Tags that don't contain the artist's name.
    public static func safeTags(_ tags: [String], artist: String) -> [String] {
        let key = ArtistKey.make(artist)
        return tags.filter { tag in
            let tagKey = ArtistKey.make(tag)
            return !tagKey.isEmpty && !tagKey.contains(key) && !key.contains(tagKey)
        }
    }

    // MARK: The three clues

    private static func vibe(_ card: SongCard) -> Clue? {
        let tags = Array(safeTags(card.tags, artist: card.artist).prefix(2))
        let decade = card.releaseYear.map { $0 / 10 * 10 }
        return tags.isEmpty && decade == nil ? nil : .vibe(tags: tags, decade: decade)
    }

    private static func connection(_ card: SongCard, likedArtists: Set<String>) -> Clue? {
        guard card.source == .similar, let name = card.reasons.first else { return nil }
        return .similar(artist: name, isLiked: likedArtists.contains(ArtistKey.make(name)))
    }

    private static func scale(_ card: SongCard) -> Clue? {
        if let listeners = card.listeners, listeners > 0 {
            switch listeners {
            case ..<50_000: return .fewerListeners(than: 50_000)
            case ..<250_000: return .fewerListeners(than: 250_000)
            case 2_000_000...: return .millionsOfListeners(listeners / 1_000_000)
            default: break
            }
        }
        return card.country.map(Clue.country)
    }

    /// Very short names ("U2", "Air") are matched as whole words, so they don't hide every clue.
    /// Only the data can give a song away: the words around it are the same on every card.
    private static func givesAway(_ clue: Clue, _ card: SongCard) -> Bool {
        let data = switch clue {
        case .vibe(let tags, let decade): (tags + [decade.map { "\($0)s" } ?? ""]).joined(separator: " · ")
        case .similar(let artist, _): artist
        case .country(let name): name
        case .fewerListeners, .millionsOfListeners, .mystery: ""
        }
        let words = " " + ArtistKey.make(data).map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined() + " "
        return [card.artistKey, ArtistKey.make(card.title)].contains { !$0.isEmpty && words.contains(" \($0) ") }
    }
}
