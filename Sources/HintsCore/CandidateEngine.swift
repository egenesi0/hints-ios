import Foundation

public struct Seed: Hashable, Sendable {
    public let name: String
    public let weight: Double

    public init(name: String, weight: Double) {
        self.name = name
        self.weight = weight
    }
}

public struct EngineRequest: Sendable {
    public var picks: [String]                 // artists chosen at onboarding
    public var history: [HistoryEntry]
    public var hiddenGem: Double               // 0...1
    public var mood: MoodDeck?
    public var queued: [SongCard]              // already waiting, so not offered again
    public var count: Int
    public var now: Date

    public init(
        picks: [String], history: [HistoryEntry], hiddenGem: Double = 0, mood: MoodDeck? = nil,
        queued: [SongCard] = [], count: Int = 30, now: Date = .now
    ) {
        self.picks = picks
        self.history = history
        self.hiddenGem = hiddenGem
        self.mood = mood
        self.queued = queued
        self.count = count
        self.now = now
    }
}

/// Seeds → similar artists → one unseen track each → cards from the Apple catalog.
public struct CandidateEngine: Sendable {
    private let proxy: any ProxyClient
    private let catalog: any CatalogResolver

    public init(proxy: any ProxyClient, catalog: any CatalogResolver) {
        self.proxy = proxy
        self.catalog = catalog
    }

    /// Fewer cards than asked for is normal. Throws only when a failure left nothing to show.
    public func cards(for request: EngineRequest) async throws -> [SongCard] {
        let liked = Self.likedArtists(request.history)
        let weights = Ranking.tagWeights(request.history.map { Swipe($0.direction, tags: $0.tags) })
        let blocked = Self.blockedArtists(request)

        var firstError: (any Error)?
        let main: [Candidate]
        if let mood = request.mood {
            main = await fromTags(mood.tags, source: .mood, blocked: blocked, error: &firstError)
        } else {
            main = await fromSeeds(Self.seeds(picks: request.picks, history: request.history), blocked: blocked, error: &firstError)
        }

        var explore: [Candidate] = []
        if request.mood == nil, let tag = weights.filter({ $0.value > 0 }).max(by: { ($0.value, $1.key) < ($1.value, $0.key) })?.key {
            var ignored: (any Error)?
            let known = Set(main.map(\.key))
            explore = await fromTags([tag], source: .exploration, blocked: blocked.union(known), error: &ignored)
        }

        // Listeners and tags cost one request per artist, so only the best get them.
        let pool = request.hiddenGem > 0 ? request.count * 2 : request.count * 3 / 2
        let mainInfos = await infos(Array(main.prefix(pool)), error: &firstError)
        let exploreInfos = await infos(Array(explore.prefix(request.count / 4 + 1)), error: &firstError)

        let day = DayKey.make(request.now)
        func ranked(_ items: [Detailed]) -> [Detailed] {
            items.map { item in
                (item, Ranking.score(
                    songID: item.candidate.key, tags: item.info.tags,
                    artistScore: item.candidate.score * Self.gemMultiplier(listeners: item.info.listeners, slider: request.hiddenGem),
                    weights: weights, day: day
                ))
            }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
        }
        let order = Self.mix(ranked(mainInfos), ranked(exploreInfos))

        let seen = Self.seenSongs(request)
        let picks: [Pick] = order.compactMap { item in
            let track = item.info.topTracks.prefix(3).first { !seen.keys.contains(Self.songKey($0, item.info.name)) }
            return track.map { Pick(detailed: item, title: $0) }
        }

        var cards: [SongCard] = []
        var ids = seen.ids
        // In small steps, to stop as soon as there are enough.
        for start in stride(from: 0, to: picks.count, by: 6) where cards.count < request.count {
            let batch = Array(picks[start..<min(start + 6, picks.count)])
            let results = await Self.parallel(batch) { try await catalog.resolve(title: $0.title, artist: $0.detailed.info.name) }
            var failures = 0
            for (pick, result) in zip(batch, results) {
                switch result {
                case .failure(let error):
                    firstError = firstError ?? error
                    failures += 1
                case .success(let track):
                    guard let track, track.previewURL != nil, ids.insert(track.id).inserted,
                          cards.count < request.count else { continue }
                    cards.append(Self.card(track, pick: pick, liked: liked))
                }
            }
            // Offline, or Apple's search limit is reached. Asking again now would only make it worse.
            if failures == batch.count { break }
        }
        try Task.checkCancellation()
        if cards.isEmpty, let firstError { throw firstError }
        return cards
    }

    // MARK: Rules, as plain functions

    /// Most recent and most liked artists first, then the onboarding picks. At most 25.
    public static func seeds(picks: [String], history: [HistoryEntry]) -> [Seed] {
        let experienced = history.count >= 20
        var likes: [String: (name: String, count: Int, last: Date)] = [:]
        for entry in history where entry.direction == .right {
            let old = likes[entry.artistKey]
            likes[entry.artistKey] = (old?.name ?? entry.artist, (old?.count ?? 0) + 1, max(old?.last ?? .distantPast, entry.swipedAt))
        }
        let liked = likes.values
            .sorted { ($0.count, $0.last, $0.name) > ($1.count, $1.last, $1.name) }
            .map { Seed(name: $0.name, weight: (experienced ? 1.5 : 1) + min(Double($0.count - 1) * 0.25, 1)) }
        let chosen = picks
            .filter { likes[ArtistKey.make($0)] == nil }
            .map { Seed(name: $0, weight: experienced ? 0.75 : 1) }
        // Keep room for the picks, so a long history doesn't erase them.
        let likedRoom = 25 - min(chosen.count, 5)
        return Array((liked.prefix(likedRoom) + chosen).prefix(25))
    }

    /// At 0 the slider does nothing. At 1 small artists rise.
    public static func gemMultiplier(listeners: Int?, slider: Double) -> Double {
        guard let listeners else { return 1 }
        return pow(1 / log10(Double(max(listeners, 0)) + 10), slider * 2)
    }

    public static func likedArtists(_ history: [HistoryEntry]) -> Set<String> {
        Set(history.filter { $0.direction == .right }.map(\.artistKey))
    }

    /// Seeds, artists passed on twice, and artists already waiting in the queue.
    static func blockedArtists(_ request: EngineRequest) -> Set<String> {
        var passes: [String: Int] = [:]
        for entry in request.history where entry.direction == .left { passes[entry.artistKey, default: 0] += 1 }
        var blocked = Set(passes.filter { $0.value >= 2 }.keys)
        blocked.formUnion(request.queued.map(\.artistKey))
        if request.mood == nil {
            blocked.formUnion(seeds(picks: request.picks, history: request.history).map { ArtistKey.make($0.name) })
        }
        return blocked
    }

    static func songKey(_ title: String, _ artist: String) -> String { ArtistKey.make(artist) + "|" + ArtistKey.make(title) }

    static func seenSongs(_ request: EngineRequest) -> (ids: Set<String>, keys: Set<String>) {
        let hidden = request.history.filter { $0.hidesSong(at: request.now) }
        return (
            Set(hidden.map(\.songID) + request.queued.map(\.id)),
            Set(hidden.map { songKey($0.title, $0.artist) } + request.queued.map { songKey($0.title, $0.artist) })
        )
    }

    /// Every 8th item comes from `extra`.
    static func mix<Item>(_ main: [Item], _ extra: [Item]) -> [Item] {
        var result: [Item] = []
        var extras = extra.makeIterator()
        for item in main {
            if result.count % 8 == 7, let next = extras.next() { result.append(next) }
            result.append(item)
        }
        while let next = extras.next(), main.isEmpty { result.append(next) }
        return result
    }

    // MARK: Steps

    struct Candidate: Sendable {
        let name: String
        var score: Double
        var reasons: [(name: String, score: Double)]
        let source: CardSource
        var key: String { ArtistKey.make(name) }
    }
    struct Detailed: Sendable { let candidate: Candidate; let info: ArtistInfo }
    struct Pick: Sendable { let detailed: Detailed; let title: String }

    private func fromSeeds(_ seeds: [Seed], blocked: Set<String>, error: inout (any Error)?) async -> [Candidate] {
        let results = await Self.parallel(seeds) { try await proxy.similarArtists(to: $0.name) }
        var found: [String: Candidate] = [:]
        for (seed, result) in zip(seeds, results) {
            switch result {
            case .failure(let failure): error = error ?? failure
            case .success(let artists):
                for artist in artists {
                    let key = ArtistKey.make(artist.name)
                    guard !key.isEmpty, !blocked.contains(key) else { continue }
                    let score = seed.weight * artist.match
                    found[key, default: Candidate(name: artist.name, score: 0, reasons: [], source: .similar)].score += score
                    found[key]?.reasons.append((seed.name, score))
                }
            }
        }
        return found.values.sorted { ($0.score, $1.name) > ($1.score, $0.name) }
    }

    private func fromTags(_ tags: [String], source: CardSource, blocked: Set<String>, error: inout (any Error)?) async -> [Candidate] {
        let results = await Self.parallel(tags) { try await proxy.topArtists(tag: $0) }
        var found: [String: Candidate] = [:]
        for result in results {
            switch result {
            case .failure(let failure): error = error ?? failure
            case .success(let names):
                for (index, name) in names.enumerated() {
                    let key = ArtistKey.make(name)
                    guard !key.isEmpty, !blocked.contains(key) else { continue }
                    found[key, default: Candidate(name: name, score: 0, reasons: [], source: source)].score += 1 / (1 + Double(index) / 10)
                }
            }
        }
        return found.values.sorted { ($0.score, $1.name) > ($1.score, $0.name) }
    }

    private func infos(_ candidates: [Candidate], error: inout (any Error)?) async -> [Detailed] {
        let results = await Self.parallel(candidates) { try await proxy.artistInfo($0.name) }
        var found: [Detailed] = []
        for (candidate, result) in zip(candidates, results) {
            switch result {
            case .success(let info): found.append(Detailed(candidate: candidate, info: info))
            case .failure(let failure): error = error ?? failure
            }
        }
        return found
    }

    private static func card(_ track: ResolvedTrack, pick: Pick, liked: Set<String>) -> SongCard {
        let candidate = pick.detailed.candidate
        let info = pick.detailed.info
        var card = SongCard(
            id: track.id, title: track.title, artist: track.artist, album: track.album, releaseYear: track.releaseYear,
            tags: Array(ClueBuilder.safeTags(info.tags.map { $0.lowercased() }, artist: track.artist).prefix(5)),
            listeners: info.listeners, artworkURL: track.artworkURL, previewURL: track.previewURL,
            appleMusicURL: track.appleMusicURL,
            reasons: candidate.reasons.sorted { $0.score > $1.score }.prefix(2).map(\.name),
            source: candidate.source
        )
        card.clues = ClueBuilder.clues(for: card, likedArtists: liked)
        return card
    }

    /// Runs `work` on every item, 6 at a time, and keeps the order.
    static func parallel<Item: Sendable, Output: Sendable>(
        _ items: [Item], _ work: @escaping @Sendable (Item) async throws -> Output
    ) async -> [Result<Output, any Error>] {
        await withTaskGroup(of: (Int, Result<Output, any Error>).self) { group in
            var results = [Result<Output, any Error>?](repeating: nil, count: items.count)
            var next = 0
            func start() {
                guard next < items.count else { return }
                let index = next
                let item = items[index]
                next += 1
                group.addTask {
                    do { return (index, .success(try await work(item))) } catch { return (index, .failure(error)) }
                }
            }
            for _ in 0..<6 { start() }
            while let (index, result) = await group.next() {
                results[index] = result
                start()
            }
            return results.map { $0 ?? .failure(CancellationError()) }
        }
    }
}
