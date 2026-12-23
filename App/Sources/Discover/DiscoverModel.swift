import Foundation
import HintsCore
import MusicKit
import Observation

@MainActor
@Observable
final class DiscoverModel {
    private(set) var queue: [SongCard] = []
    private(set) var cluesShown = 1
    private(set) var isRevealed = false
    private(set) var isLoading = false
    private(set) var isOffline = false
    private(set) var isExhausted = false
    private(set) var mood: MoodDeck?
    private(set) var undoStack: [(card: SongCard, record: SwipeRecord)] = []
    let hum = HumReactor(resting: .listening)

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private var generation = 0

    init(app: AppModel) {
        self.app = app
        if Launch.screen == .offline { isOffline = true }
        if Launch.screen == .revealed { isRevealed = true }
        if Launch.isDemo { cluesShown = 2 }
    }

    var current: SongCard? { queue.first }
    var sourceName: String { mood?.localizedTitle ?? String(localized: "For you") }

    // MARK: Cards

    /// Adds cards when fewer than 10 are left.
    func refill() async {
        guard !isLoading, !isExhausted, queue.count < 10, Launch.screen != .offline else { return }
        isLoading = true
        let mine = generation
        let request = EngineRequest(
            picks: app.store.seeds.map(\.displayName), history: app.store.entries,
            hiddenGem: app.settings.hiddenGem, mood: mood, queued: queue,
            // Without Apple Music access, Apple allows only about 20 searches a minute.
            count: MusicAuthorization.currentStatus == .authorized ? 30 : 12
        )
        do {
            let found = try await cards(for: request)
            guard mine == generation else { return }
            // Swipes made while loading count too.
            let hidden = Set(app.store.entries.filter { $0.hidesSong(at: .now) }.map(\.songID) + queue.map(\.id))
            let wasEmpty = queue.isEmpty
            let fresh = found.filter { !hidden.contains($0.id) }
            queue += fresh
            isExhausted = app.isDemo || fresh.isEmpty
            isOffline = false
            if wasEmpty { loadAudio() }
        } catch {
            guard mine == generation else { return }
            isOffline = true
        }
        isLoading = false
    }

    private func cards(for request: EngineRequest) async throws -> [SongCard] {
        guard !app.isDemo, let proxy = app.proxy else { return DemoContent.shared.cards(for: request) }
        return try await CandidateEngine(proxy: proxy, catalog: MusicKitCatalog()).cards(for: request)
    }

    /// Throws away the queue, after the source or the taste settings changed.
    func restart(mood: MoodDeck? = nil) {
        generation += 1
        self.mood = mood
        queue = []
        undoStack = []
        isLoading = false
        isExhausted = false
        isOffline = false
        showNext()
        Task { await refill() }
    }

    func retry() {
        isOffline = false
        Task { await refill() }
    }

    // MARK: Actions

    func showClue() {
        guard let current, !isRevealed, cluesShown < current.clues.count else { return }
        cluesShown += 1
        hum.react(.curious)
        app.haptics.clue()
    }

    func reveal() {
        guard let current, !isRevealed else { return }
        isRevealed = true
        hum.react(.curious)
        app.haptics.clue()
        Task { await app.fetchLinks(for: current) }
    }

    func swipe(_ direction: SwipeDirection) {
        guard let card = queue.first else { return }
        queue.removeFirst()
        let record = app.store.record(
            card, direction, clues: cluesShown, context: mood.map { "mood:\($0.id)" } ?? "discover", links: app.links(for: card)
        )
        undoStack = Array((undoStack + [(card: card, record: record)]).suffix(10))
        switch direction {
        case .right:
            hum.react(.like)
            Task { await app.fetchLinks(for: card) }
        case .left: hum.react(.pass)
        case .up: hum.react(.sleeping)
        }
        // A like brings new artists, so an empty search may find something now.
        if direction == .right, !app.isDemo { isExhausted = false }
        showNext()
        Task { await refill() }
    }

    func undo() {
        guard let last = undoStack.popLast() else { return }
        app.store.delete(last.record)
        queue.insert(last.card, at: 0)
        showNext()
    }

    private func showNext() {
        cluesShown = 1
        isRevealed = false
        loadAudio()
    }

    func loadAudio() {
        guard app.tab == .discover, !app.showsOnboarding else { return }
        app.player.load(current?.previewURL, next: queue.dropFirst().first?.previewURL, autoplay: app.settings.autoplay)
    }
}
