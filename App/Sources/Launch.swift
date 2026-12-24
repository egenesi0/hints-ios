import Foundation

/// Launch arguments, for CI screenshots: `-demo YES -screen crate`.
enum Launch {
    enum Screen: String {
        case discover, revealed, drag, caughtup, offline, onboarding1, onboarding2, artistsscrolled, onboarding3
        case daily, dailyreveal, dailydone, crate, cratescrolled, cratesearch, settings, yourartists, hum
    }

    static let isDemo = UserDefaults.standard.bool(forKey: "demo")
    static let screen: Screen? = isDemo ? UserDefaults.standard.string(forKey: "screen").flatMap(Screen.init) : nil
}
