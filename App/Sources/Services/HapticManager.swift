import UIKit

@MainActor
struct HapticManager {
    var isOn: () -> Bool

    func threshold() { play(.light) }
    func commit() { play(.medium) }
    func clue() { play(.soft) }

    private func play(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard isOn() else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
