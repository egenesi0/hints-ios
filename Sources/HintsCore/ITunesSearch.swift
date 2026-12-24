import Foundation

/// The iTunes Search API: Apple's catalog without an account or a permission.
public enum ITunesSearch {
    public static func url(title: String, artist: String, country: String) -> URL? {
        var parts = URLComponents(string: "https://itunes.apple.com/search")
        parts?.queryItems = [
            URLQueryItem(name: "term", value: "\(artist) \(title)"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "10"),
            URLQueryItem(name: "country", value: country),
        ]
        return parts?.url
    }

    public static func tracks(from data: Data) throws -> [ResolvedTrack] {
        struct Answer: Decodable { let results: [Song] }
        struct Song: Decodable {
            let trackId: Int?
            let trackName: String?
            let artistName: String?
            let collectionName: String?
            let releaseDate: String?
            let artworkUrl100: String?
            let previewUrl: String?
            let trackViewUrl: String?
        }
        return try JSONDecoder().decode(Answer.self, from: data).results.compactMap { song in
            guard let id = song.trackId, let title = song.trackName, let artist = song.artistName else { return nil }
            return ResolvedTrack(
                id: String(id), title: title, artist: artist, album: song.collectionName,
                releaseYear: song.releaseDate.flatMap { Int($0.prefix(4)) },
                artworkURL: song.artworkUrl100.flatMap { URL(string: $0.replacingOccurrences(of: "100x100", with: "600x600")) },
                previewURL: song.previewUrl.flatMap(URL.init(string:)),
                appleMusicURL: song.trackViewUrl.flatMap(URL.init(string:))
            )
        }
    }
}

/// Album covers that stand for artists: Apple gives no artist photos without the user's permission.
extension ITunesSearch {
    /// All the covers in one request. They are the same everywhere, so it always asks the US store.
    public static func coversURL(albums: [Int]) -> URL? {
        var parts = URLComponents(string: "https://itunes.apple.com/lookup")
        parts?.queryItems = [
            URLQueryItem(name: "id", value: albums.map(String.init).joined(separator: ",")),
            URLQueryItem(name: "country", value: "US"),
        ]
        return parts?.url
    }

    public static func albumsURL(artist: String, country: String) -> URL? {
        var parts = URLComponents(string: "https://itunes.apple.com/search")
        parts?.queryItems = [
            URLQueryItem(name: "term", value: artist),
            URLQueryItem(name: "entity", value: "album"),
            URLQueryItem(name: "attribute", value: "artistTerm"),
            URLQueryItem(name: "limit", value: "10"),
            URLQueryItem(name: "country", value: country),
        ]
        return parts?.url
    }

    public struct Album: Sendable {
        public let id: Int
        public let artist: String
        public let coverURL: URL
    }

    public static func albums(from data: Data) throws -> [Album] {
        struct Answer: Decodable { let results: [Item] }
        struct Item: Decodable {
            let collectionId: Int?
            let artistName: String?
            let artworkUrl100: String?
        }
        return try JSONDecoder().decode(Answer.self, from: data).results.compactMap { item in
            guard let id = item.collectionId, let artist = item.artistName,
                  let cover = item.artworkUrl100.flatMap({ URL(string: $0.replacingOccurrences(of: "100x100", with: "300x300")) })
            else { return nil }
            return Album(id: id, artist: artist, coverURL: cover)
        }
    }
}

public enum CatalogMatch {
    /// The first result that really is this song. Searches also return covers and other artists.
    public static func best(_ tracks: [ResolvedTrack], title: String, artist: String) -> ResolvedTrack? {
        let artistKey = ArtistKey.make(artist)
        let titleKey = ArtistKey.make(title)
        let matches = tracks.filter { track in
            let found = ArtistKey.make(track.artist)
            let sameArtist = found == artistKey || found.hasPrefix(artistKey + " ") || found.hasPrefix(artistKey + ",")
            return sameArtist && ArtistKey.make(track.title).hasPrefix(titleKey)
        }
        return matches.first { ArtistKey.make($0.title) == titleKey && $0.previewURL != nil }
            ?? matches.first { $0.previewURL != nil }
    }
}
