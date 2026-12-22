import Foundation
import Testing
@testable import HintsCore

struct ClueTests {
    private func card(tags: [String] = [], year: Int? = nil, listeners: Int? = nil, country: String? = nil, reasons: [String] = [], artist: String = "Velvet Harbor", source: CardSource = .similar) -> SongCard {
        SongCard(id: "1", title: "Saltwater Hours", artist: artist, releaseYear: year, tags: tags, listeners: listeners, country: country, reasons: reasons, source: source)
    }

    @Test func allThree() {
        let clues = ClueBuilder.clues(for: card(tags: ["dream pop", "indie"], year: 2014, listeners: 12_000, reasons: ["Beach House"]), likedArtists: ["beach house"])
        #expect(clues == ["Dream pop · indie · 2010s", "Similar to Beach House, which you liked", "A hidden gem: under 50k listeners"])
    }

    @Test func missingDataSkipsClues() {
        #expect(ClueBuilder.clues(for: card(year: 1999), likedArtists: []) == ["1990s"])
        #expect(ClueBuilder.clues(for: card(country: "Australia"), likedArtists: []) == ["From Australia"])
        #expect(ClueBuilder.clues(for: card(), likedArtists: []).count == 1)
    }

    @Test func picksAreNotCalledLikes() {
        #expect(ClueBuilder.clues(for: card(reasons: ["Air"]), likedArtists: []) == ["Similar to Air, one of your picks"])
    }

    @Test func neverNamesTheArtist() {
        let clues = ClueBuilder.clues(for: card(tags: ["velvet harbor", "Velvet Harbor fans", "shoegaze"]), likedArtists: [])
        #expect(clues == ["Shoegaze"])
        #expect(ClueBuilder.clues(for: card(tags: ["beyonce"], year: 2003, artist: "Beyoncé"), likedArtists: []) == ["2000s"])
    }

    @Test func bigNumbers() {
        #expect(ClueBuilder.clues(for: card(listeners: 2_400_000), likedArtists: []) == ["A fan favourite: 2M+ listeners"])
    }

    @Test func whyThis() {
        #expect(ClueBuilder.why(card(reasons: ["Khruangbin", "Men I Trust"]), likedArtists: ["khruangbin", "men i trust"]) == "Because you liked Khruangbin and Men I Trust")
        #expect(ClueBuilder.why(card(reasons: ["Air"]), likedArtists: []) == "Because you picked Air")
        #expect(ClueBuilder.why(card(tags: ["jazz"], source: .exploration), likedArtists: []) == "Something new in jazz")
    }
}

struct LinkTests {
    private let card = SongCard(id: "123", title: "Q&A + You/Me", artist: "Sigur Rós", appleMusicURL: URL(string: "https://music.apple.com/us/song/123"))

    @Test func searchFallbacks() {
        #expect(Links.url(for: .youtubeMusic, card: card, links: nil)?.absoluteString == "https://music.youtube.com/search?q=Sigur%20R%C3%B3s%20Q%26A%20%2B%20You/Me")
        #expect(Links.url(for: .spotify, card: card, links: nil)?.absoluteString.hasPrefix("https://open.spotify.com/search/Sigur%20R%C3%B3s%20Q&A") == true)
        #expect(Links.url(for: .appleMusic, card: card, links: nil) == card.appleMusicURL)
        #expect(Links.share(card, links: nil)?.absoluteString == "https://song.link/i/123")
    }

    @Test func exactLinksWin() {
        let links = ServiceLinks(page: URL(string: "https://song.link/x"), spotify: URL(string: "https://open.spotify.com/track/1"))
        #expect(Links.url(for: .spotify, card: card, links: links) == links.spotify)
        #expect(Links.url(for: .other, card: card, links: links) == links.page)
    }

    @Test func tracklist() {
        #expect(Links.tracklist([card, card]) == "Sigur Rós - Q&A + You/Me\nSigur Rós - Q&A + You/Me")
    }
}

struct DailyTests {
    @Test func scoreAndShare() {
        let guesses = [DailyGuess(decadeRight: true, genreRight: false), DailyGuess(decadeRight: true, genreRight: true)]
        #expect(DailyScore.total(guesses) == 3)
        #expect(DailyScore.shareText(day: "2026-12-22", guesses: guesses, streak: 7) == "hints. Daily Blind 2026-12-22\n3/4\n📅 🟩🟩\n🎸 ⬛️🟩\n🔥 7 days")
    }

    @Test func streaks() {
        let today = DayKey.make(now), yesterday = DayKey.daysBefore(1, now), before = DayKey.daysBefore(3, now)
        #expect(DailyScore.streak(days: [today, yesterday, before], now: now) == 2)
        #expect(DailyScore.streak(days: [yesterday], now: now) == 1)
        #expect(DailyScore.streak(days: [before], now: now) == 0)
    }

    @Test func daysAreUTC() {
        #expect(DayKey.make(Date(timeIntervalSince1970: 0)) == "1970-01-01")
        #expect(DayKey.nextDay(after: Date(timeIntervalSince1970: 5)) == Date(timeIntervalSince1970: 86_400))
    }
}

struct DedupTests {
    @Test func latestWins() {
        let old = entry("A", .left, title: "1", daysAgo: 3), new = entry("A", .right, title: "1", daysAgo: 1), other = entry("B", .up, title: "2", daysAgo: 2)
        let result = Dedup.latest([old, other, new], key: \.songID, date: \.swipedAt)
        #expect(result.kept == [new, other])
        #expect(result.duplicates == [old])
    }
}

struct CatalogTests {
    @Test func parsesAndPicksTheRightSong() throws {
        let json = """
        {"resultCount":4,"results":[
         {"trackId":1,"trackName":"Space Song (Cover)","artistName":"Karaoke Kings","previewUrl":"https://a.test/1"},
         {"trackId":2,"trackName":"Space Song (Live)","artistName":"Beach House","previewUrl":"https://a.test/2"},
         {"trackId":3,"trackName":"Space Song","artistName":"Beach House","releaseDate":"2015-08-28T12:00:00Z","artworkUrl100":"https://a.test/100x100bb.jpg","previewUrl":"https://a.test/3"},
         {"collectionName":"no track"}]}
        """
        let tracks = try ITunesSearch.tracks(from: Data(json.utf8))
        #expect(tracks.count == 3)
        let best = CatalogMatch.best(tracks, title: "space song", artist: "Beach House")
        #expect(best?.id == "3")
        #expect(best?.releaseYear == 2015)
        #expect(best?.artworkURL?.absoluteString == "https://a.test/600x600bb.jpg")
        #expect(CatalogMatch.best(tracks, title: "Myth", artist: "Beach House") == nil)
    }
}
