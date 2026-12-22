import Foundation

public enum MusicService: String, CaseIterable, Codable, Sendable, Identifiable {
    case appleMusic, youtubeMusic, spotify, other

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .appleMusic: "Apple Music"
        case .youtubeMusic: "YouTube Music"
        case .spotify: "Spotify"
        case .other: "Something else"
        }
    }
}

/// What the proxy keeps of an Odesli answer.
public struct ServiceLinks: Codable, Hashable, Sendable {
    public let page: URL?             // song.link page, opens in any service
    public let appleMusic: URL?
    public let youtubeMusic: URL?
    public let spotify: URL?

    public init(page: URL? = nil, appleMusic: URL? = nil, youtubeMusic: URL? = nil, spotify: URL? = nil) {
        self.page = page
        self.appleMusic = appleMusic
        self.youtubeMusic = youtubeMusic
        self.spotify = spotify
    }
}

public enum Links {
    /// The exact song when Odesli knows it, else a search in that service.
    public static func url(for service: MusicService, card: SongCard, links: ServiceLinks?) -> URL? {
        let query = "\(card.artist) \(card.title)"
        switch service {
        case .appleMusic:
            return card.appleMusicURL ?? links?.appleMusic
                ?? search("https://music.apple.com/search", query: "term", query)
        case .youtubeMusic:
            return links?.youtubeMusic ?? search("https://music.youtube.com/search", query: "q", query)
        case .spotify:
            guard let link = links?.spotify else {
                return URL(string: "https://open.spotify.com/search/")?.appending(path: escapedSlashes(query))
            }
            return link
        case .other:
            return share(card, links: links)
        }
    }

    /// A link that opens in whatever app the other person uses.
    public static func share(_ card: SongCard, links: ServiceLinks?) -> URL? {
        if let page = links?.page { return page }
        guard let apple = card.appleMusicURL else { return nil }
        return Int(card.id) == nil ? apple : URL(string: "https://song.link/i/\(card.id)")
    }

    /// `Artist - Title` lines, for Soundiiz and TuneMyMusic.
    public static func tracklist(_ cards: [SongCard]) -> String {
        cards.map { "\($0.artist) - \($0.title)" }.joined(separator: "\n")
    }

    private static func search(_ base: String, query name: String, _ value: String) -> URL? {
        guard var parts = URLComponents(string: base) else { return nil }
        parts.queryItems = [URLQueryItem(name: name, value: value)]
        // URLComponents leaves "+" alone, and servers read it as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url
    }

    private static func escapedSlashes(_ text: String) -> String {
        text.replacingOccurrences(of: "/", with: " ")
    }
}
