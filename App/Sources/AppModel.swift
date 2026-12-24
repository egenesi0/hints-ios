import Foundation
import HintsCore
import Observation
import StoreKit

@MainActor
@Observable
final class AppSettings {
    var service: MusicService { didSet { defaults.set(service.rawValue, forKey: "service") } }
    var hiddenGem: Double { didSet { defaults.set(hiddenGem, forKey: "hiddenGem") } }
    var autoplay: Bool { didSet { defaults.set(autoplay, forKey: "autoplay") } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: "haptics") } }
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: "hasOnboarded") } }
    var wantsDemo: Bool { didSet { defaults.set(wantsDemo, forKey: "wantsDemo") } }

    @ObservationIgnored private let defaults = UserDefaults.standard

    init() {
        defaults.register(defaults: ["autoplay": true, "haptics": true])
        service = defaults.string(forKey: "service").flatMap(MusicService.init) ?? .appleMusic
        hiddenGem = defaults.double(forKey: "hiddenGem")
        autoplay = defaults.bool(forKey: "autoplay")
        haptics = defaults.bool(forKey: "haptics")
        hasOnboarded = defaults.bool(forKey: "hasOnboarded")
        wantsDemo = defaults.bool(forKey: "wantsDemo")
    }
}

enum AppTab: Hashable { case discover, daily, crate }

/// Owns the services and the state shared between screens.
@MainActor
@Observable
final class AppModel {
    let settings = AppSettings()
    let store: HistoryStore
    let player = AudioPreviewPlayer()
    let moods: [MoodDeck] = Bundle.main.json("moods")
    @ObservationIgnored private(set) var discover: DiscoverModel!
    @ObservationIgnored private(set) var daily: DailyModel!
    var tab = AppTab.discover
    var showsOnboarding: Bool
    /// Keeps the tabs from flashing on first launch, before onboarding slides over them.
    private(set) var hidesTabs = false

    let proxy = LiveProxyClient.configured
    /// True while the songs come from the app itself.
    var isDemo: Bool { Launch.isDemo || proxy == nil || settings.wantsDemo }
    var haptics: HapticManager { HapticManager { [settings] in settings.haptics } }

    init() {
        store = HistoryStore(inMemory: Launch.isDemo)
        showsOnboarding = false
        if Launch.isDemo { fillForScreenshots() }
        showsOnboarding = Launch.screen.map { [.onboarding1, .onboarding2, .artistsscrolled, .onboarding3].contains($0) } ?? !settings.hasOnboarded
        hidesTabs = showsOnboarding
        discover = DiscoverModel(app: self)
        daily = DailyModel(app: self)
        switch Launch.screen {
        case .daily, .dailyreveal, .dailydone: tab = .daily
        case .crate, .cratescrolled, .cratesearch, .settings, .yourartists: tab = .crate
        default: break
        }
    }

    func start() async {
        if !showsOnboarding { await discover.refill() }
        playCurrentTab()
    }

    func finishOnboarding(artists: [String], service: MusicService) {
        store.setSeeds(artists)
        settings.service = service
        settings.hasOnboarded = true
        showsOnboarding = false
        hidesTabs = false
        discover.restart()
    }

    /// One player for the whole app, so it follows the visible tab.
    func playCurrentTab() {
        guard !showsOnboarding else { return player.pause() }
        switch tab {
        case .discover: discover.loadAudio()
        case .daily: daily.loadAudio()
        case .crate: player.pause()
        }
    }

    // MARK: Links

    private var linkCache: [String: ServiceLinks] = [:]

    func links(for card: SongCard) -> ServiceLinks? {
        linkCache[card.id] ?? store.swipes.first { $0.songID == card.id }?.links
    }

    func fetchLinks(for card: SongCard) async {
        guard !isDemo, let proxy, links(for: card) == nil, let url = card.appleMusicURL,
              let links = try? await proxy.links(for: url) else { return }
        linkCache[card.id] = links
        if let record = store.crate.first(where: { $0.songID == card.id }) {
            record.links = links
            store.save()
        }
    }

    /// Test tools show in TestFlight and in the Simulator, never in the App Store.
    static func showsTestTools() async -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        guard let result = try? await AppTransaction.shared else { return false }
        return result.unsafePayloadValue.environment != .production
        #endif
    }

    private func fillForScreenshots() {
        player.freeze(at: 12)
        store.setSeeds(["Beach House", "Khruangbin", "Air"])
        let demo = DemoContent.shared
        for (index, card) in demo.cards.suffix(8).enumerated() {
            store.record(card, .right, clues: 2, context: "discover", at: .now.addingTimeInterval(Double(index - 9) * 7_200))
        }
        for days in 1...6 {
            store.finishDaily(day: DayKey.daysBefore(days, .now), guesses: [])
        }
        if Launch.screen == .caughtup {
            for card in demo.cards.dropLast(8) { store.record(card, .left, clues: 0, context: "discover") }
        }
    }
}
