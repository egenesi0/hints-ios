import HintsCore
import SwiftUI

struct ArtworkView: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Color.mysteryCover.overlay {
                    Image(systemName: "music.note").font(.title2).foregroundStyle(Color.mysteryGlyph.opacity(0.6))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The "?" cover. It flips into the artwork, and the player stays on top.
struct MysteryCoverView: View {
    let card: SongCard
    let isRevealed: Bool
    let player: AudioPreviewPlayer
    let onReveal: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var glyph = 112.0
    // The front turns to 90°, then the back comes from -90°. Edge-on, both are invisible.
    @State private var front = 0.0
    @State private var back = -90.0

    var body: some View {
        // The size comes from this shape, never from the picture.
        Color.clear
            .overlay {
                ZStack {
                    side(angle: back) { ArtworkView(url: card.artworkURL) }
                        .opacity(reduceMotion ? (isRevealed ? 1 : 0) : 1)
                    side(angle: front) { mystery }
                        .opacity(reduceMotion ? (isRevealed ? 0 : 1) : 1)
                }
            }
            .overlay(alignment: .bottom) {
                PreviewControls(player: player, look: isRevealed ? .onCover : .onMystery)
                    .padding(12)
                    .background(alignment: .bottom) {
                        // Keeps the white controls readable on a light sleeve.
                        LinearGradient(colors: [.clear, .black.opacity(isRevealed ? 0.55 : 0)], startPoint: .top, endPoint: .bottom)
                            .frame(height: 110)
                            .allowsHitTesting(false)
                    }
            }
            .overlay(alignment: .topTrailing) {
                if !isRevealed {
                    Button("Reveal", systemImage: "eye.fill", action: onReveal)
                        .font(.footnote.weight(.semibold))
                        .secondaryButton()
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .padding(12)
                        .transition(.opacity)
                }
            }
            .clipShape(.rect(cornerRadius: 24, style: .continuous))
            .animation(.easeInOut(duration: 0.3), value: isRevealed)
            .onAppear {
                front = isRevealed ? 90 : 0
                back = isRevealed ? 0 : -90
            }
            .onChange(of: isRevealed) { _, revealed in
                guard revealed else { return }
                withAnimation(.easeIn(duration: 0.225)) { front = 90 }
                withAnimation(.easeOut(duration: 0.225).delay(0.225)) { back = 0 }
            }
    }

    private var mystery: some View {
        GeometryReader { proxy in
            // On small phones the cover is short, and the player takes its lower 60 points.
            let isShort = proxy.size.height < 180
            Text(verbatim: "?")
                .font(.system(size: isShort ? max(proxy.size.height - 70, 30) : min(glyph, 150), weight: .heavy, design: .rounded))
                .foregroundStyle(Color.mysteryGlyph)
                .padding(.bottom, isShort ? 52 : 24)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .accessibilityLabel("Mystery song")
        }
        .background(Color.mysteryCover)
    }

    private func side(angle: Double, @ViewBuilder content: () -> some View) -> some View {
        // An overlay, so a square picture can't make the cover taller than it is.
        Color.clear
            .overlay { content() }
            .clipShape(.rect(cornerRadius: 24, style: .continuous))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
    }
}
