import SwiftUI

/// Hum with a title and a line of text: loading, empty and error screens.
struct HumMessage<Actions: View>: View {
    let mood: HumMood
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    var size: CGFloat = 220
    @ViewBuilder var actions: Actions

    var body: some View {
        // On small phones or with huge text Hum shrinks first, then the message scrolls. It is never cut off.
        ViewThatFits(in: .vertical) {
            content(humSize: size)
            content(humSize: size * 0.6)
            ScrollView { content(humSize: size * 0.5).padding(.vertical, 16) }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(humSize: CGFloat) -> some View {
        VStack(spacing: 24) {
            HumView(mood: mood, size: humSize)
            VStack(spacing: 6) {
                Text(title).font(.title2.bold())
                if let message { Text(message).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 12) { actions }
                .frame(maxWidth: 280)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
