import Foundation
import HintsCore
import MusicKit

/// Apple's catalog through MusicKit when the user allowed it, else through the iTunes Search API.
struct MusicKitCatalog: CatalogResolver {
    func resolve(title: String, artist: String) async throws -> ResolvedTrack? {
        if MusicAuthorization.currentStatus == .authorized,
           let track = try? await searchMusicKit(title: title, artist: artist) {
            return track
        }
        return try await searchITunes(title: title, artist: artist)
    }

    private func searchMusicKit(title: String, artist: String) async throws -> ResolvedTrack? {
        var request = MusicCatalogSearchRequest(term: "\(artist) \(title)", types: [Song.self])
        request.limit = 10
        let songs = try await request.response().songs
        let tracks = songs.map { song in
            ResolvedTrack(
                id: song.id.rawValue, title: song.title, artist: song.artistName, album: song.albumTitle,
                releaseYear: song.releaseDate.map { Calendar(identifier: .gregorian).component(.year, from: $0) },
                artworkURL: song.artwork?.url(width: 600, height: 600),
                previewURL: song.previewAssets?.first?.url, appleMusicURL: song.url
            )
        }
        return CatalogMatch.best(Array(tracks), title: title, artist: artist)
    }

    private func searchITunes(title: String, artist: String) async throws -> ResolvedTrack? {
        let country = Locale.current.region?.identifier ?? "US"
        return CatalogMatch.best(try await Self.search(title: title, artist: artist, country: country), title: title, artist: artist)
    }

    static func search(title: String, artist: String, country: String) async throws -> [ResolvedTrack] {
        guard let url = ITunesSearch.url(title: title, artist: artist, country: country) else { return [] }
        let (data, response) = try await URLSession.shared.data(from: url)
        // Apple allows about 20 searches a minute, then answers 403 or 429.
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try ITunesSearch.tracks(from: data)
    }
}

/// Covers for the artist picker, from the iTunes Search API. An artist without one keeps the letter.
enum ArtistCovers {
    static func covers(albums: [Int]) async throws -> [Int: URL] {
        let found = try await albums(at: ITunesSearch.coversURL(albums: albums))
        return Dictionary(found.map { ($0.id, $0.coverURL) }, uniquingKeysWith: { first, _ in first })
    }

    static func cover(artist: String) async throws -> URL? {
        let country = Locale.current.region?.identifier ?? "US"
        let key = ArtistKey.make(artist)
        return try await albums(at: ITunesSearch.albumsURL(artist: artist, country: country))
            .first { ArtistKey.make($0.artist) == key }?.coverURL
    }

    private static func albums(at url: URL?) async throws -> [ITunesSearch.Album] {
        guard let url else { return [] }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try ITunesSearch.albums(from: data)
    }
}
