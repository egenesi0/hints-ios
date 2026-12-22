import Foundation
import Testing
@testable import HintsCore

struct EngineTests {
    private func run(_ proxy: FakeProxy, _ catalog: FakeCatalog = FakeCatalog(), _ request: EngineRequest) async throws -> [SongCard] {
        try await CandidateEngine(proxy: proxy, catalog: catalog).cards(for: request)
    }

    private let beach = FakeProxy(similar: [
        "Beach House": [.init(name: "Alvvays", match: 0.9), .init(name: "Slowdive", match: 0.5)],
        "Khruangbin": [.init(name: "Slowdive", match: 0.7), .init(name: "Beach House", match: 1)],
    ])

    @Test func ranksBySummedMatchAndSkipsSeeds() async throws {
        let cards = try await run(beach, .init(), EngineRequest(picks: ["Beach House", "Khruangbin"], history: [], now: now))
        #expect(cards.map(\.artist) == ["Slowdive", "Alvvays"])
        #expect(cards[0].reasons == ["Khruangbin", "Beach House"])
        #expect(cards.allSatisfy { (1...3).contains($0.clues.count) })
    }

    @Test func artistsPassedTwiceAreGone() async throws {
        let history = [entry("Slowdive", .left, title: "a"), entry("Slowdive", .left, title: "b"), entry("Alvvays", .left, title: "c")]
        let cards = try await run(beach, .init(), EngineRequest(picks: ["Beach House"], history: history, now: now))
        #expect(cards.map(\.artist) == ["Alvvays"])
    }

    @Test func seenSongsGiveWayToTheNextTopTrack() async throws {
        let history = [entry("Alvvays", .left, title: "Alvvays one")]
        let cards = try await run(beach, .init(), EngineRequest(picks: ["Beach House"], history: history, now: now))
        #expect(cards.first { $0.artist == "Alvvays" }?.title == "Alvvays two")
    }

    @Test(arguments: [(29.0, "Alvvays two"), (-1.0, "Alvvays one")])
    func snoozedSongsComeBack(days: Double, title: String) async throws {
        let history = [entry("Alvvays", .up, title: "Alvvays one", snoozeDays: days)]
        let cards = try await run(beach, .init(), EngineRequest(picks: ["Beach House"], history: history, now: now))
        #expect(cards.first { $0.artist == "Alvvays" }?.title == title)
    }

    @Test func dropsTracksWithoutPreview() async throws {
        let cards = try await run(beach, FakeCatalog(withoutPreview: ["Alvvays"]), EngineRequest(picks: ["Beach House"], history: [], now: now))
        #expect(cards.map(\.artist) == ["Slowdive"])
    }

    @Test func queuedArtistsAreNotRepeated() async throws {
        let queued = [SongCard(id: "q", title: "q", artist: "Alvvays")]
        let cards = try await run(beach, .init(), EngineRequest(picks: ["Beach House"], history: [], queued: queued, now: now))
        #expect(cards.map(\.artist) == ["Slowdive"])
    }

    @Test func offlineThrowsAndNoMatchesDoesNot() async throws {
        await #expect(throws: FakeError.self) {
            try await run(FakeProxy(isOffline: true), .init(), EngineRequest(picks: ["Beach House"], history: [], now: now))
        }
        #expect(try await run(FakeProxy(), .init(), EngineRequest(picks: ["Nobody"], history: [], now: now)).isEmpty)
    }

    @Test func oneInEightIsExploration() async throws {
        let similar = (0..<40).map { SimilarArtist(name: "S\($0)", match: 0.5) }
        let proxy = FakeProxy(similar: ["Seed": similar], tagArtists: ["jazz": (0..<20).map { "J\($0)" }])
        let request = EngineRequest(picks: ["Seed"], history: [entry("Liked", .right, tags: ["jazz"])], count: 24, now: now)
        let cards = try await run(proxy, .init(), request)
        #expect(cards.count == 24)
        #expect(cards.filter { $0.source == .exploration }.count == 3)
    }

    @Test func moodsUseTheirTags() async throws {
        let mood = MoodDeck(id: "late", title: "Late", subtitle: "", tags: ["chillwave"], accentHex: "", iconName: "moon")
        let cards = try await run(FakeProxy(tagArtists: ["chillwave": ["Washed Out"]]), .init(), EngineRequest(picks: [], history: [], mood: mood, now: now))
        #expect(cards.map(\.artist) == ["Washed Out"])
        #expect(cards[0].source == .mood)
    }

    @Test func hiddenGemSlider() {
        #expect(CandidateEngine.gemMultiplier(listeners: 5_000_000, slider: 0) == 1)
        let small = CandidateEngine.gemMultiplier(listeners: 5_000, slider: 1)
        let big = CandidateEngine.gemMultiplier(listeners: 5_000_000, slider: 1)
        #expect(small > big * 2)
    }

    @Test func likedSeedsWeighMoreAfterTwentySwipes() {
        let early = CandidateEngine.seeds(picks: ["Pick"], history: [entry("Liked", .right)])
        #expect(early.map(\.weight) == [1, 1])
        let history = [entry("Liked", .right)] + (0..<20).map { entry("P\($0)", .left, title: "\($0)") }
        let later = CandidateEngine.seeds(picks: ["Pick"], history: history)
        #expect(later.map(\.name) == ["Liked", "Pick"])
        #expect(later[0].weight > later[1].weight)
        let many = CandidateEngine.seeds(picks: ["Pick"], history: (0..<60).map { entry("L\($0)", .right, title: "\($0)") })
        #expect(many.count == 25)
        #expect(many.last?.name == "Pick")
    }
}
