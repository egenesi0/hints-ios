import Testing
@testable import HintsCore

struct SongSearchTests {
    @Test(arguments: ["", "  ", "hyper", "BJORK", "björk", "bjork hyper", "ballad  bj"])
    func finds(_ query: String) {
        #expect(SongSearch.matches(query, title: "Hyperballad", artist: "Björk"))
    }

    @Test(arguments: ["air", "bjork joga"])
    func misses(_ query: String) {
        #expect(!SongSearch.matches(query, title: "Hyperballad", artist: "Björk"))
    }
}
