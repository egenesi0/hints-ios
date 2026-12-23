import Foundation
import MusicKit

/// Keeps a "hints" playlist in the user's Apple Music library.
enum PlaylistExporter {
    enum Failure: LocalizedError {
        case notAllowed, noSubscription, nothingFound

        var errorDescription: String? {
            switch self {
            case .notAllowed: String(localized: "Allow hints to use Apple Music in the Settings app, then try again.")
            case .noSubscription: String(localized: "Saving a playlist needs an Apple Music subscription.")
            case .nothingFound: String(localized: "These songs aren't in your country's Apple Music catalog.")
            }
        }
    }

    private static let exportedKey = "exportedSongIDs"

    static var hasExported: Bool { UserDefaults.standard.stringArray(forKey: exportedKey)?.isEmpty == false }

    /// False only when we know it can't work, so the option can be hidden.
    static func isAvailable() async -> Bool {
        switch MusicAuthorization.currentStatus {
        case .notDetermined: true
        case .authorized: (try? await MusicSubscription.current.canPlayCatalogContent) ?? true
        default: false
        }
    }

    /// Adds the songs that aren't in the playlist yet. Returns how many were added.
    static func save(songIDs: [String]) async throws -> Int {
        guard await MusicAuthorization.request() == .authorized else { throw Failure.notAllowed }
        guard try await MusicSubscription.current.canPlayCatalogContent else { throw Failure.noSubscription }

        let playlist = try await existingPlaylist()
        // If the user deleted the playlist, start again with every song.
        let exported = playlist == nil ? [] : Set(UserDefaults.standard.stringArray(forKey: exportedKey) ?? [])
        let missing = songIDs.filter { !exported.contains($0) }
        guard !missing.isEmpty else { return 0 }

        let request = MusicCatalogResourceRequest<Song>(matching: \.id, memberOf: missing.map { MusicItemID($0) })
        let songs = Array(try await request.response().items)
        guard !songs.isEmpty else { throw Failure.nothingFound }

        var saved = exported
        func remember(_ song: Song) {
            saved.insert(song.id.rawValue)
            UserDefaults.standard.set(Array(saved), forKey: exportedKey)
        }
        if let playlist {
            for song in songs {
                try await MusicLibrary.shared.add(song, to: playlist)
                remember(song)
            }
        } else {
            _ = try await MusicLibrary.shared.createPlaylist(name: "hints", description: String(localized: "Songs I found by ear."), items: songs)
            songs.forEach(remember)
        }
        return songs.count
    }

    private static func existingPlaylist() async throws -> Playlist? {
        var request = MusicLibraryRequest<Playlist>()
        request.filter(text: "hints")
        return try await request.response().items.first { $0.name == "hints" }
    }
}
