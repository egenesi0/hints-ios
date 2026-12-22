import Testing
@testable import HintsCore

@Test func likesRaiseAndPassesLowerTags() {
    let weights = Ranking.tagWeights([
        Swipe(.right, tags: ["dream pop", "indie"]),
        Swipe(.left, tags: ["indie"]),
    ])
    #expect(weights == ["dream pop": 1.5, "indie": -0.5])
}

@Test func snoozeIsNeutral() {
    #expect(Ranking.tagWeights([Swipe(.up, tags: ["jazz"])]).isEmpty)
}

@Test func likedTagsRankHigher() {
    let weights = ["jazz": 1.5, "metal": -2.0]
    func score(_ tag: String) -> Double {
        Ranking.score(songID: "1", tags: [tag], artistScore: 0.5, weights: weights, day: "2026-12-22")
    }
    #expect(score("jazz") > score("folk"))
    #expect(score("folk") > score("metal"))
}

/// Fixed numbers, so a change that makes the order differ between launches fails here.
@Test func jitterIsStable() {
    #expect(Ranking.jitter("a") == 0.0824)
    #expect(Ranking.jitter("2026-12-22:1") != Ranking.jitter("2026-12-23:1"))
    #expect((0..<500).allSatisfy { (0..<0.1).contains(Ranking.jitter("\($0)")) })
}
