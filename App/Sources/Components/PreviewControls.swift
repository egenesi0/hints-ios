import SwiftUI

/// Play button and progress bar.
struct PreviewControls: View {
    enum Look { case onCover, onMystery, onPanel }

    let player: AudioPreviewPlayer
    var look = Look.onCover

    private var track: Color {
        switch look {
        case .onCover: .white
        case .onMystery: .mysteryGlyph
        case .onPanel: .primary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 44, height: 44)
                    .background(.white, in: .circle)
                    .shadow(color: .black.opacity(look == .onCover ? 0 : 0.12), radius: 4, y: 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Pause preview" : "Play preview")

            Capsule()
                .fill(track.opacity(0.28))
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(track).frame(width: proxy.size.width * player.progress)
                    }
                }
                .animation(.linear(duration: 0.2), value: player.progress)
                .accessibilityHidden(true)

            Text(Duration.seconds(player.elapsed), format: .time(pattern: .minuteSecond))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(track)
                .accessibilityHidden(true)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
