import Foundation
@testable import HintsCore

struct FakeError: Error {}

struct FakeProxy: ProxyClient {
    var similar: [String: [SimilarArtist]] = [:]
    var listeners: [String: Int] = [:]
    var tags: [String: [String]] = [:]
    var tagArtists: [String: [String]] = [:]
    var isOffline = false

    func similarArtists(to artist: String) async throws -> [SimilarArtist] {
        if isOffline { throw FakeError() }
        return similar[artist] ?? []
    }
    func artistInfo(_ artist: String) async throws -> ArtistInfo {
        if isOffline { throw FakeError() }
        return ArtistInfo(name: artist, listeners: listeners[artist], tags: tags[artist] ?? ["indie"],
                          topTracks: ["\(artist) one", "\(artist) two", "\(artist) three", "\(artist) four"])
    }
    func topArtists(tag: String) async throws -> [String] {
        if isOffline { throw FakeError() }
        return tagArtists[tag] ?? []
    }
    func links(for appleMusicURL: URL) async throws -> ServiceLinks { ServiceLinks() }
    func daily() async throws -> DailyRounds { DailyRounds(day: "2026-12-22", rounds: []) }
}

struct FakeCatalog: CatalogResolver {
    var withoutPreview: Set<String> = []

    func resolve(title: String, artist: String) async throws -> ResolvedTrack? {
        ResolvedTrack(id: title, title: title, artist: artist, releaseYear: 2014,
                      previewURL: withoutPreview.contains(artist) ? nil : URL(string: "https://example.com/a.m4a"))
    }
}

let now = Date(timeIntervalSince1970: 1_798_000_000)

func entry(_ artist: String, _ direction: SwipeDirection, title: String = "x", tags: [String] = [], daysAgo: Double = 1, snoozeDays: Double? = nil) -> HistoryEntry {
    HistoryEntry(songID: title, title: title, artist: artist, direction: direction, tags: tags,
                 swipedAt: now.addingTimeInterval(-daysAgo * 86_400),
                 snoozedUntil: snoozeDays.map { now.addingTimeInterval($0 * 86_400) })
}
