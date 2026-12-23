import Foundation
import HintsCore
import Observation

@MainActor
@Observable
final class DailyModel {
    enum Phase { case loading, offline, guessing, revealed, done }

    private struct Progress: Codable { let day: String; let guesses: [DailyGuess] }

    private(set) var phase = Phase.loading
    private(set) var set: DailySet?
    private(set) var guesses: [DailyGuess] = []
    var decade: Int?
    var genre: String?

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private var isLoading = false

    init(app: AppModel) { self.app = app }

    /// While a card is revealed its guess is already in `guesses`.
    var index: Int { phase == .revealed ? guesses.count - 1 : guesses.count }
    var current: DailyCard? { self.set.flatMap { $0.cards.indices.contains(index) ? $0.cards[index] : nil } }
    var canLockIn: Bool { decade != nil && genre != nil }

    var shareText: String {
        let streak = app.store.streak
        return DailyScore.shareText(
            day: set?.day ?? DayKey.make(.now), guesses: guesses, streak: streak > 1 ? String(localized: "\(streak) days") : nil
        )
    }

    func load() async {
        guard set == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        phase = .loading
        do {
            let loaded: DailySet
            if !app.isDemo, let proxy = app.proxy {
                loaded = try await liveSet(proxy)
            } else {
                loaded = DailySet(day: DayKey.make(.now), cards: DemoContent.shared.daily)
            }
            set = loaded
            guesses = savedGuesses(for: loaded)
            phase = guesses.count >= loaded.cards.count ? .done : .guessing
            prepareScreenshot()
            loadAudio()
        } catch {
            phase = .offline
        }
    }

    func refreshIfNewDay() async {
        guard let set, set.day != DayKey.make(.now) else { return }
        await reload()
    }

    func reload() async {
        set = nil
        guesses = []
        decade = nil
        genre = nil
        await load()
    }

    func lockIn() {
        guard phase == .guessing, let card = current, let decade, let genre else { return }
        guesses.append(DailyGuess(decade: decade, genre: genre, for: card))
        phase = .revealed
        saveProgress()
        app.haptics.commit()
        Task { await app.fetchLinks(for: card.card) }
    }

    func swipe(_ direction: SwipeDirection) {
        guard phase == .revealed, let card = current, let set else { return }
        app.store.record(card.card, direction, clues: 1, context: "daily", links: app.links(for: card.card))
        decade = nil
        genre = nil
        if guesses.count >= set.cards.count {
            app.store.finishDaily(day: set.day, guesses: guesses)
            phase = .done
        } else {
            phase = .guessing
        }
        loadAudio()
    }

    func loadAudio() {
        guard app.tab == .daily, !app.showsOnboarding else { return }
        let following = set?.cards.dropFirst(index + 1).first?.card.previewURL
        app.player.load(phase == .done ? nil : current?.card.previewURL, next: following, autoplay: app.settings.autoplay)
    }

    /// Looked up once a day: it takes 5 to 10 searches, and Apple limits those.
    private func liveSet(_ proxy: LiveProxyClient) async throws -> DailySet {
        if let data = UserDefaults.standard.data(forKey: "dailySet"),
           let saved = try? JSONDecoder().decode(DailySet.self, from: data), saved.day == DayKey.make(.now) {
            return saved
        }
        let set = try await DailyBuilder.build(try await proxy.daily()) { title, artist in
            try await MusicKitCatalog.search(title: title, artist: artist, country: "US")
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(set), forKey: "dailySet")
        return set
    }

    // MARK: Progress, so closing the app doesn't lose the game

    private func savedGuesses(for set: DailySet) -> [DailyGuess] {
        guard !Launch.isDemo, let data = UserDefaults.standard.data(forKey: "dailyProgress"),
              let progress = try? JSONDecoder().decode(Progress.self, from: data), progress.day == set.day else { return [] }
        // Closed after the last guess, before the last swipe.
        if progress.guesses.count >= set.cards.count { app.store.finishDaily(day: set.day, guesses: progress.guesses) }
        return Array(progress.guesses.prefix(set.cards.count))
    }

    private func saveProgress() {
        guard !Launch.isDemo, let set else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(Progress(day: set.day, guesses: guesses)), forKey: "dailyProgress")
    }

    private func prepareScreenshot() {
        let right = DailyGuess(decadeRight: true, genreRight: true)
        switch Launch.screen {
        case .daily:
            guesses = [right]
            decade = 1990
            genre = "Trip-hop"
        case .dailyreveal:
            guesses = [right, DailyGuess(decadeRight: true, genreRight: false)]
            phase = .revealed
        case .dailydone:
            guesses = [right, right, DailyGuess(decadeRight: false, genreRight: true), DailyGuess(decadeRight: true, genreRight: false), right]
            if let set { app.store.finishDaily(day: set.day, guesses: guesses) }
            phase = .done
        default: break
        }
    }
}
