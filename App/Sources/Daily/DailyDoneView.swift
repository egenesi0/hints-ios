import HintsCore
import SwiftUI

struct DailyDoneView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var picture: Image?

    var body: some View {
        let guesses = app.daily.guesses
        ScrollView {
            VStack(spacing: 22) {
                HumView(mood: .streak, size: typeSize.isAccessibilitySize ? 120 : 200)
                VStack(spacing: 4) {
                    Text("\(DailyScore.total(guesses)) out of \(guesses.count * 2)").font(.title.bold())
                    if app.store.streak > 0 {
                        Text("\(app.store.streak)-day streak").font(.headline).foregroundStyle(.orange)
                    }
                }
                ResultGrid(guesses: guesses)
                    .padding(16)
                    .background(Color.panel, in: .rect(cornerRadius: 26, style: .continuous))
                share
                TimelineView(.everyMinute) { timeline in
                    let left = DayKey.nextDay(after: timeline.date).timeIntervalSince(timeline.date)
                    Text("Next songs in \(Duration.seconds(left), format: .units(allowed: [.hours, .minutes], width: .narrow))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task { picture = render() }
    }

    @ViewBuilder
    private var share: some View {
        let label = PrimaryLabel(title: "Share Result")
        if let picture {
            ShareLink(item: picture, message: Text(app.daily.shareText), preview: SharePreview("Daily Blind", image: picture)) { label }
                .primaryButton()
        } else {
            ShareLink(item: app.daily.shareText) { label }.primaryButton()
        }
    }

    private func render() -> Image? {
        let renderer = ImageRenderer(content: DailyShareCard(day: app.daily.set?.day ?? "", guesses: app.daily.guesses, streak: app.store.streak))
        renderer.scale = 3
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}

struct ResultGrid: View {
    let guesses: [DailyGuess]

    var body: some View {
        VStack(spacing: 10) {
            row("Decade", guesses.map(\.decadeRight))
            row("Genre", guesses.map(\.genreRight))
        }
    }

    private func row(_ name: LocalizedStringKey, _ marks: [Bool]) -> some View {
        HStack(spacing: 8) {
            Text(name).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5)
                .frame(width: 74, alignment: .leading)
            ForEach(Array(marks.enumerated()), id: \.offset) { _, isRight in
                Image(systemName: isRight ? "checkmark" : "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isRight ? Color.black : Color.primary)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(isRight ? Color.green : Color(.systemFill), in: .rect(cornerRadius: 10))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue("\(marks.count { $0 }) of \(marks.count) right")
    }
}

/// The picture people share. No titles or artists, so it spoils nothing.
struct DailyShareCard: View {
    let day: String
    let guesses: [DailyGuess]
    let streak: Int

    var body: some View {
        VStack(spacing: 18) {
            Text("\(Text(verbatim: "hints").foregroundStyle(.white))\(Text(verbatim: ".").foregroundStyle(Color(hex: "#8FA8FF")))")
                .font(.custom("Syne-ExtraBold", fixedSize: 40))
            Text("Daily Blind · \(day)").font(.subheadline).foregroundStyle(.white.opacity(0.7))
            Text("\(DailyScore.total(guesses)) out of \(guesses.count * 2)").font(.title.bold()).foregroundStyle(.white)
            ResultGrid(guesses: guesses)
            if streak > 1 { Text("\(streak)-day streak").font(.headline).foregroundStyle(.orange) }
        }
        .padding(28)
        .frame(width: 360)
        .background(Color(hex: "#2A3050"))
        .environment(\.colorScheme, .dark)
    }
}
