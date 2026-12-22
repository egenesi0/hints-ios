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
