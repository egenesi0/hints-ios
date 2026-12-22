import HintsCore
import SwiftUI

/// The inside of a Discover card, before and after the reveal.
struct CardContentView: View {
    let card: SongCard
    let cluesShown: Int
    let isRevealed: Bool
    let onReveal: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView { stack }.scrollBounceBehavior(.basedOnSize)
            } else {
                stack
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.panel)
        .clipShape(.rect(cornerRadius: 34, style: .continuous))
        .contentShape(.rect(cornerRadius: 34, style: .continuous))
    }

    private var stack: some View {
        VStack(spacing: 12) {
            MysteryCoverView(card: card, isRevealed: isRevealed, player: app.player, onReveal: onReveal)
                .frame(minHeight: isRevealed ? 80 : 112, idealHeight: 212, maxHeight: 212)
            if isRevealed {
                RevealedDetails(card: card, clues: cluesShown).transition(.opacity)
            } else {
                ClueListView(clues: card.clues, shown: cluesShown).transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .animation(.easeInOut(duration: 0.3), value: isRevealed)
    }
}
