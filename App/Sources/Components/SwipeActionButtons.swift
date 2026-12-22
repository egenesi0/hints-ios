import HintsCore
import SwiftUI

struct SwipeActionButtons: View {
    let action: (SwipeDirection) -> Void

    var body: some View {
        HStack(spacing: 24) {
            button(.left, size: 62)
            button(.up, size: 50)
            button(.right, size: 62)
        }
    }

    private func button(_ direction: SwipeDirection, size: CGFloat) -> some View {
        Button { action(direction) } label: {
            Image(systemName: direction.symbol)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(direction.color)
                .glassCircle(size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(direction.name))
    }
}
