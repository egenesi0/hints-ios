import Foundation
import HintsCore

/// The songs in demo_cards.json. Used in demo mode, and until the proxy is deployed.
struct DemoContent {
    let cards: [SongCard]
    let daily: [DailyCard]

    static let shared: DemoContent = {
        struct File: Decodable { let cards: [SongCard]; let daily: [DailyCard] }
        let file: File = Bundle.main.json("demo_cards")
        return DemoContent(cards: file.cards, daily: file.daily)
    }()

    func cards(for request: EngineRequest) -> [SongCard] {
        let hidden = Set(request.history.filter { $0.hidesSong(at: request.now) }.map(\.songID) + request.queued.map(\.id))
        let liked = CandidateEngine.likedArtists(request.history)
        return cards.filter { !hidden.contains($0.id) }
            .filter { card in
                guard let mood = request.mood else { return true }
                return card.tags.contains { tag in mood.tags.contains { $0.contains(tag) || tag.contains($0) } }
            }
            .map { card in
                var card = card
                if request.mood != nil { card.source = .mood }
                card.clues = ClueBuilder.clues(for: card, likedArtists: liked)
                return card
            }
    }
}

extension Bundle {
    /// For files that ship with the app: if one is broken, the build is broken.
    func json<Content: Decodable>(_ name: String) -> Content {
        do {
            guard let url = url(forResource: name, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
            return try JSONDecoder().decode(Content.self, from: Data(contentsOf: url))
        } catch {
            fatalError("\(name).json: \(error)")
        }
    }
}
