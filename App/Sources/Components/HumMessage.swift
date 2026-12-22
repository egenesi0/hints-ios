import SwiftUI

/// Hum with a title and a line of text: loading, empty and error screens.
struct HumMessage<Actions: View>: View {
    let mood: HumMood
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    var size: CGFloat = 220
    @ViewBuilder var actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 24) {
            HumView(mood: mood, size: typeSize.isAccessibilitySize ? size * 0.55 : size)
            VStack(spacing: 6) {
                Text(title).font(.title2.bold())
                if let message { Text(message).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.center)
            VStack(spacing: 12) { actions }.frame(maxWidth: 280)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
