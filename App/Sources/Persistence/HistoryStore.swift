import Foundation
import HintsCore
import Observation
import SwiftData

/// Everything the user did, read from SwiftData once and kept in memory.
@MainActor
@Observable
final class HistoryStore {
    private(set) var swipes: [SwipeRecord] = []       // the latest per song, newest first
    private(set) var seeds: [TasteSeed] = []
    private(set) var dailyResults: [DailyResult] = []

    @ObservationIgnored private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init(inMemory: Bool) {
        let schema = Schema([SwipeRecord.self, TasteSeed.self, DailyResult.self])
        // Local only until iCloud sync is turned on: docs/spec.md, section 16.4.
        let onDisk = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: schema, configurations: onDisk)
        } catch {
            fatalError("The model container could not be opened: \(error)")
        }
        reload()
    }

    var crate: [SwipeRecord] { swipes.filter { $0.direction == .right } }
    var entries: [HistoryEntry] {
        swipes.map {
            HistoryEntry(songID: $0.songID, title: $0.cachedTitle, artist: $0.cachedArtist, direction: $0.direction,
                         tags: $0.tags, swipedAt: $0.swipedAt, snoozedUntil: $0.snoozedUntil)
        }
    }
    var likedArtists: Set<String> { CandidateEngine.likedArtists(entries) }

    /// Reads everything, and deletes older duplicates (two devices can write the same song).
    func reload() {
        let allSwipes = (try? context.fetch(FetchDescriptor<SwipeRecord>())) ?? []
        let swipeResult = Dedup.latest(allSwipes, key: { $0.songID }, date: { $0.swipedAt })
        let allSeeds = (try? context.fetch(FetchDescriptor<TasteSeed>())) ?? []
        let seedResult = Dedup.latest(allSeeds, key: { $0.artistKey }, date: { $0.addedAt })
        let allResults = (try? context.fetch(FetchDescriptor<DailyResult>())) ?? []
        let dailyResult = Dedup.latest(allResults, key: { $0.dayKey }, date: { $0.completedAt })
        swipeResult.duplicates.forEach(context.delete)
        seedResult.duplicates.forEach(context.delete)
        dailyResult.duplicates.forEach(context.delete)
        save()
        swipes = swipeResult.kept
        seeds = seedResult.kept
        dailyResults = dailyResult.kept
    }

    @discardableResult
    func record(_ card: SongCard, _ direction: SwipeDirection, clues: Int, context name: String, links: ServiceLinks? = nil, at date: Date = .now) -> SwipeRecord {
        let record = SwipeRecord(card: card, direction: direction, cluesRevealed: clues, context: name, at: date)
        if direction == .right { record.links = links }
        // A snoozed song that came back replaces its old record.
        swipes.filter { $0.songID == card.id }.forEach(context.delete)
        swipes.removeAll { $0.songID == card.id }
        context.insert(record)
        swipes.insert(record, at: 0)
        save()
        return record
    }

    func delete(_ record: SwipeRecord) {
        swipes.removeAll { $0 === record }
        context.delete(record)
        save()
    }

    /// Out of the Crate and neutral for taste, but not offered again.
    func removeFromCrate(_ record: SwipeRecord) {
        record.direction = .up
        record.snoozedUntil = .distantFuture
        save()
    }

    /// Takes back `removeFromCrate`.
    func returnToCrate(_ record: SwipeRecord) {
        record.direction = .right
        record.snoozedUntil = nil
        save()
    }

    var snoozed: [SwipeRecord] { swipes.filter { $0.direction == .up && $0.snoozedUntil != .distantFuture } }

    func resurfaceSnoozed() { snoozed.forEach(delete) }

    func setSeeds(_ names: [String]) {
        seeds.forEach(context.delete)
        seeds = names.map { TasteSeed(name: $0) }
        seeds.forEach(context.insert)
        save()
    }

    func finishDaily(day: String, guesses: [DailyGuess]) {
        guard !dailyResults.contains(where: { $0.dayKey == day }) else { return }
        let result = DailyResult(dayKey: day)
        result.correctDecades = guesses.count { $0.decadeRight }
        result.correctGenres = guesses.count { $0.genreRight }
        context.insert(result)
        dailyResults.insert(result, at: 0)
        result.shareText = DailyScore.localizedShareText(day: day, guesses: guesses, streak: streak)
        save()
    }

    var streak: Int { DailyScore.streak(days: Set(dailyResults.map(\.dayKey)), now: .now) }

    /// Swipes and results. The onboarding picks stay.
    func resetHistory() {
        swipes.forEach(context.delete)
        dailyResults.forEach(context.delete)
        swipes = []
        dailyResults = []
        save()
    }

    func save() { try? context.save() }
}
