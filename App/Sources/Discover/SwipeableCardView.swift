import HintsCore
import SwiftUI

/// A card that can be thrown right, left or up. Give it the song's id with `.id()`,
/// so every song starts with a fresh, centred card.
struct SwipeableCardView<Content: View>: View {
    /// Set by the buttons under the card, to throw it without a drag.
    @Binding var command: SwipeDirection?
    let haptics: HapticManager
    let onSwipe: (SwipeDirection) -> Void
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset = Launch.screen == .drag ? CGSize(width: 96, height: 6) : .zero
    @State private var opacity = 1.0
    @State private var armed: SwipeDirection?
    @State private var isLeaving = false

    var body: some View {
        content
            .overlay { stamps }
            .rotationEffect(.degrees(reduceMotion ? 0 : offset.width / 20))
            .offset(offset)
            .opacity(opacity)
            .gesture(drag)
            .onChange(of: command) { _, direction in
                guard let direction else { return }
                command = nil
                haptics.commit()
                leave(direction)
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !isLeaving else { return }
                offset = value.translation
                let now = Self.commit(value.translation)
                if now != armed {
                    if now != nil { haptics.threshold() }
                    armed = now
                }
            }
            .onEnded { value in
                guard !isLeaving else { return }
                armed = nil
                if let direction = Self.commit(value.translation) ?? Self.flick(value) {
                    haptics.commit()
                    leave(direction)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { offset = .zero }
                }
            }
    }

    private static func commit(_ offset: CGSize) -> SwipeDirection? {
        if offset.height < -110, abs(offset.height) > abs(offset.width) * 1.2 { return .up }
        if abs(offset.width) > 115 { return offset.width > 0 ? .right : .left }
        return nil
    }

    private static func flick(_ value: DragGesture.Value) -> SwipeDirection? {
        let end = value.predictedEndTranslation.width
        // The same side as the finger moved, so a flick back cancels.
        guard abs(end) > 180, end * value.translation.width > 0,
              abs(value.translation.width) > abs(value.translation.height) else { return nil }
        return end > 0 ? .right : .left
    }

    private func leave(_ direction: SwipeDirection) {
        guard !isLeaving else { return }
        isLeaving = true
        withAnimation(.easeIn(duration: 0.2)) {
            if reduceMotion {
                offset = .zero
                opacity = 0
            } else {
                switch direction {
                case .right: offset = CGSize(width: 560, height: offset.height)
                case .left: offset = CGSize(width: -560, height: offset.height)
                case .up: offset = CGSize(width: offset.width, height: -900)
                }
            }
        } completion: {
            onSwipe(direction)
        }
    }

    // MARK: Stamps

    private var stamps: some View {
        ZStack {
            stamp("LIKE", .green, degrees: -12, amount: fade(offset.width, from: 40, to: 115))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            stamp("PASS", .red, degrees: 12, amount: fade(-offset.width, from: 40, to: 115))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            stamp("LATER", .orange, degrees: 0, amount: abs(offset.width) > 60 ? 0 : fade(-offset.height, from: 50, to: 110))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .padding(30)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func fade(_ distance: CGFloat, from start: CGFloat, to end: CGFloat) -> Double {
        distance < start ? 0 : min(0.35 + 0.65 * (distance - start) / (end - start), 1)
    }

    private func stamp(_ text: LocalizedStringKey, _ color: Color, degrees: Double, amount: Double) -> some View {
        Text(text)
            .font(.largeTitle.weight(.heavy))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Color.panel.opacity(0.85), in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(color, lineWidth: 4) }
            .rotationEffect(.degrees(degrees))
            .opacity(amount)
    }
}
