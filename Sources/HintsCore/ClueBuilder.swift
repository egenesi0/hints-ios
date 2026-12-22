import Foundation

/// Turns music data into short clues that never give away the artist or the title.
public enum ClueBuilder {
    /// - Parameter likedArtists: keys of artists the user liked. Other reasons are onboarding picks.
    public static func clues(for card: SongCard, likedArtists: Set<String>) -> [String] {
        let clues = [vibe(card), connection(card, likedArtists: likedArtists), scale(card)]
            .compactMap(\.self)
            .filter { !givesAway($0, card) }
        // Every card needs something to show, even when its data is thin.
        return clues.isEmpty ? ["A complete mystery: trust your ears"] : clues
    }

    /// "Because you liked Khruangbin and Men I Trust"
    public static func why(_ card: SongCard, likedArtists: Set<String>) -> String {
        switch card.source {
        case .daily: return "Today's Daily Blind, the same for everyone"
        case .mood: return "From the mood you picked"
        case .exploration:
            return card.tags.first.map { "Something new in \($0)" } ?? "Something new"
        case .similar:
            let names = card.reasons.prefix(2)
            guard !names.isEmpty else { return "Picked for your taste" }
            let verb = names.allSatisfy { likedArtists.contains(ArtistKey.make($0)) } ? "liked" : "picked"
            return "Because you \(verb) " + names.joined(separator: " and ")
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

    private static func vibe(_ card: SongCard) -> String? {
        var parts = Array(safeTags(card.tags, artist: card.artist).prefix(2))
        if let first = parts.first { parts[0] = first.prefix(1).uppercased() + first.dropFirst() }
        if let year = card.releaseYear { parts.append(decade(year)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func connection(_ card: SongCard, likedArtists: Set<String>) -> String? {
        guard card.source == .similar, let name = card.reasons.first else { return nil }
        return likedArtists.contains(ArtistKey.make(name))
            ? "Similar to \(name), which you liked"
            : "Similar to \(name), one of your picks"
    }

    private static func scale(_ card: SongCard) -> String? {
        if let listeners = card.listeners, listeners > 0 {
            switch listeners {
            case ..<50_000: return "A hidden gem: under 50k listeners"
            case ..<250_000: return "Still a secret: under 250k listeners"
            case 2_000_000...: return "A fan favourite: \(listeners / 1_000_000)M+ listeners"
            default: break
            }
        }
        return card.country.map { "From \($0)" }
    }

    public static func decade(_ year: Int) -> String { "\(year / 10 * 10)s" }

    /// Very short names ("U2", "Air") are matched as whole words, so they don't hide every clue.
    private static func givesAway(_ clue: String, _ card: SongCard) -> Bool {
        let words = " " + ArtistKey.make(clue).map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined() + " "
        return [card.artistKey, ArtistKey.make(card.title)].contains { !$0.isEmpty && words.contains(" \($0) ") }
    }
}
