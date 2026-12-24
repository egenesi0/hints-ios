import Foundation

/// Search in the Crate.
public enum SongSearch {
    /// Every word must be in the title or the artist, in any order and without minding accents. An empty search matches all.
    public static func matches(_ query: String, title: String, artist: String) -> Bool {
        let song = ArtistKey.make("\(title) \(artist)")
        return ArtistKey.make(query).split(separator: " ").allSatisfy { song.contains($0) }
    }
}
