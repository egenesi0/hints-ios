import Foundation

public struct SimilarArtist: Codable, Hashable, Sendable {
    public let name: String
    public let match: Double          // 0...1

    public init(name: String, match: Double) {
        self.name = name
        self.match = match
    }
}

public struct ArtistInfo: Codable, Hashable, Sendable {
    public let name: String
    public let listeners: Int?
    public let tags: [String]
    public let topTracks: [String]    // titles, most played first

    public init(name: String, listeners: Int?, tags: [String], topTracks: [String]) {
        self.name = name
        self.listeners = listeners
        self.tags = tags
        self.topTracks = topTracks
    }
}

/// hints-proxy: Last.fm, Odesli and the daily set.
public protocol ProxyClient: Sendable {
    func similarArtists(to artist: String) async throws -> [SimilarArtist]
    func artistInfo(_ artist: String) async throws -> ArtistInfo
    func topArtists(tag: String) async throws -> [String]
    func links(for appleMusicURL: URL) async throws -> ServiceLinks
    func daily() async throws -> DailyRounds
}

/// A song found in Apple's catalog.
public struct ResolvedTrack: Hashable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String?
    public let releaseYear: Int?
    public let artworkURL: URL?
    public let previewURL: URL?
    public let appleMusicURL: URL?

    public init(
        id: String, title: String, artist: String, album: String? = nil, releaseYear: Int? = nil,
        artworkURL: URL? = nil, previewURL: URL? = nil, appleMusicURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.releaseYear = releaseYear
        self.artworkURL = artworkURL
        self.previewURL = previewURL
        self.appleMusicURL = appleMusicURL
    }
}

public protocol CatalogResolver: Sendable {
    /// Nil when the catalog doesn't have the song.
    func resolve(title: String, artist: String) async throws -> ResolvedTrack?
}
