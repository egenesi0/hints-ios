import Foundation
import HintsCore
import SwiftData

// CloudKit rules, for when sync is turned on: no unique attributes, and every
// property has a default or is optional.

@Model
final class SwipeRecord {
    var songID: String = ""
    var artistKey: String = ""
    var directionRaw: String = "up"
    var cluesRevealed: Int = 0
    var swipedAt: Date = Date.now
    var snoozedUntil: Date?
    var context: String = "discover"        // "discover" | "mood:<id>" | "daily"

    // Cached, so the Crate works offline
    var cachedTitle: String = ""
    var cachedArtist: String = ""
    var cachedAlbum: String?
    var cachedYear: Int?
    var cachedArtworkURLString: String?
    var cachedPreviewURLString: String?
    var cachedAppleMusicURLString: String?
    var cachedLinks: Data?                  // ServiceLinks
    var tags: [String] = []
    var reasons: [String] = []
    var sourceRaw: String = "similar"

    var direction: SwipeDirection {
        get { SwipeDirection(rawValue: directionRaw) ?? .up }
        set { directionRaw = newValue.rawValue }
    }

    var links: ServiceLinks? {
        get { cachedLinks.flatMap { try? JSONDecoder().decode(ServiceLinks.self, from: $0) } }
        set { cachedLinks = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var card: SongCard {
        SongCard(
            id: songID, title: cachedTitle, artist: cachedArtist, album: cachedAlbum, releaseYear: cachedYear, tags: tags,
            artworkURL: cachedArtworkURLString.flatMap(URL.init(string:)),
            previewURL: cachedPreviewURLString.flatMap(URL.init(string:)),
            appleMusicURL: cachedAppleMusicURLString.flatMap(URL.init(string:)),
            reasons: reasons, source: CardSource(rawValue: sourceRaw) ?? .similar
        )
    }

    init(card: SongCard, direction: SwipeDirection, cluesRevealed: Int, context: String, at date: Date = .now) {
        self.songID = card.id
        self.artistKey = card.artistKey
        self.directionRaw = direction.rawValue
        self.cluesRevealed = cluesRevealed
        self.swipedAt = date
        self.snoozedUntil = direction == .up ? Calendar.current.date(byAdding: .day, value: 30, to: date) : nil
        self.context = context
        self.cachedTitle = card.title
        self.cachedArtist = card.artist
        self.cachedAlbum = card.album
        self.cachedYear = card.releaseYear
        self.cachedArtworkURLString = card.artworkURL?.absoluteString
        self.cachedPreviewURLString = card.previewURL?.absoluteString
        self.cachedAppleMusicURLString = card.appleMusicURL?.absoluteString
        self.tags = card.tags
        self.reasons = card.reasons
        self.sourceRaw = card.source.rawValue
    }
}

@Model
final class TasteSeed {
    var artistKey: String = ""
    var displayName: String = ""
    var origin: String = "onboarding"       // "onboarding" | "appleMusicLibrary"
    var addedAt: Date = Date.now

    init(name: String, origin: String = "onboarding") {
        self.artistKey = ArtistKey.make(name)
        self.displayName = name
        self.origin = origin
        self.addedAt = .now
    }
}

@Model
final class DailyResult {
    var dayKey: String = ""                 // "2026-11-30" in UTC
    var correctDecades: Int = 0
    var correctGenres: Int = 0
    var shareText: String = ""
    var completedAt: Date = Date.now

    init(dayKey: String) { self.dayKey = dayKey }
}
