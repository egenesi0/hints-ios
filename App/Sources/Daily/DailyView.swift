import HintsCore
import SwiftUI

struct DailyView: View {
    @Environment(AppModel.self) private var app
    @State private var command: SwipeDirection?

    private var model: DailyModel { app.daily }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                LargeTitleHeader(title: "Daily Blind") { subtitle }
                    .padding(.horizontal, 20)
                switch model.phase {
                case .loading:
                    HumMessage(mood: .curious, title: "Picking today's songs…") { EmptyView() }
                case .offline:
                    HumMessage(mood: .offline, title: "Hum lost the signal", message: "Today's songs need a connection.") {
                        Button { Task { await model.load() } } label: { PrimaryLabel(title: "Try Again") }.primaryButton()
                    }
                case .guessing:
                    if let card = model.current { DailyGuessView(card: card) }
                case .revealed:
                    if let card = model.current { revealed(card) }
                case .done:
                    DailyDoneView()
                }
            }
            .frame(maxWidth: 560, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity)
            .background(Color.screen)
            .hiddenInlineTitle("Daily Blind")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: model.shareText) { Label("Share", systemImage: "square.and.arrow.up") }
                        .disabled(model.phase != .done)
                }
            }
            .task { await model.load() }
        }
    }

    private var subtitle: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { dateAndStreak(separator: true) }
            VStack(alignment: .leading) { dateAndStreak(separator: false) }
        }
    }

    @ViewBuilder
    private func dateAndStreak(separator: Bool) -> some View {
        Text(Date.now, format: Date.FormatStyle(capitalizationContext: .beginningOfSentence).weekday(.wide).day().month(.wide))
        if app.store.streak > 0, model.phase != .done {
            if separator { Text(verbatim: "·") }
            Label("\(app.store.streak)-day streak", systemImage: "flame.fill")
                .labelStyle(TightLabelStyle())
                .fontWeight(.semibold)
                .foregroundStyle(.orange)
        }
    }

    private func revealed(_ daily: DailyCard) -> some View {
        VStack(spacing: 16) {
            DailyProgress().padding(.horizontal, 20)
            SwipeableCardView(command: $command, haptics: app.haptics, onSwipe: model.swipe) {
                DailyRevealedCard(daily: daily, guess: model.guesses.last)
            }
            .id(daily.id)
            .frame(maxHeight: 490)
            .padding(.horizontal, 16)
            .zIndex(1)
            SwipeActionButtons { command = $0 }
        }
        .padding(.bottom, 14)
    }
}

struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon; configuration.title }
    }
}

struct DailyProgress: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let model = app.daily!
        let total = model.set?.cards.count ?? 5
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                Capsule().fill(color(index, model)).frame(height: 4)
            }
            Text("\(min(model.index + 1, total)) of \(total)")
                .font(.footnote).foregroundStyle(.secondary).padding(.leading, 6)
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Song \(min(model.index + 1, total)) of \(total)")
    }

    private func color(_ index: Int, _ model: DailyModel) -> Color {
        if index < model.guesses.count {
            let guess = model.guesses[index]
            return guess.decadeRight && guess.genreRight ? .green : guess.decadeRight || guess.genreRight ? .orange : .red
        }
        return index == model.index ? .primary : Color(.tertiarySystemFill)
    }
}

/// The player, the only clue, and the two questions.
struct DailyGuessView: View {
    let card: DailyCard
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var model = app.daily!
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DailyProgress()
                VStack(alignment: .leading, spacing: 14) {
                    PreviewControls(player: app.player, look: .onPanel)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Today's clue").font(.footnote).foregroundStyle(.secondary)
                        Text(card.localizedMood).font(.title3.weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.panel, in: .rect(cornerRadius: 26, style: .continuous))

                question("Which decade?")
                DecadePicker(options: card.decadeOptions, selection: $model.decade)
                question("Which genre?")
                genres(selection: $model.genre)
            }
            .padding(.horizontal, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button { model.lockIn() } label: { PrimaryLabel(title: "Lock In & Reveal") }
                .primaryButton()
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .disabled(!model.canLockIn)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
        }
    }

    private func question(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.footnote).textCase(.uppercase).foregroundStyle(.secondary)
            .padding(.leading, 16).padding(.bottom, -8)
            .accessibilityAddTraits(.isHeader)
    }

    private func genres(selection: Binding<String?>) -> some View {
        VStack(spacing: 0) {
            ForEach(card.genreOptions, id: \.self) { genre in
                let isSelected = selection.wrappedValue == genre
                Button { selection.wrappedValue = genre } label: {
                    HStack {
                        Text(genre)
                        Spacer()
                        if isSelected { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentColor) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(minHeight: 48)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                if genre != card.genreOptions.last { Divider().padding(.leading, 16) }
            }
        }
        .background(Color.panel, in: .rect(cornerRadius: 26, style: .continuous))
    }
}

struct DecadePicker: View {
    let options: [Int]
    @Binding var selection: Int?

    var body: some View {
        Picker("Decade", selection: $selection) {
            ForEach(options, id: \.self) { decade in
                Text(Decade.name(decade).capitalizedFirst).tag(Optional(decade))
            }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }
}

struct DailyRevealedCard: View {
    let daily: DailyCard
    let guess: DailyGuess?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MysteryCoverView(card: daily.card, isRevealed: true, player: app.player, onReveal: {})
                    .frame(height: 160)
                let marks = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                marks {
                    let decade = Decade.name(daily.decade)
                    mark(decade, right: "Yes, the \(decade)", wrong: "It was the \(decade)", isRight: guess?.decadeRight == true)
                    mark(daily.genre, right: "Yes, \(daily.genre)", wrong: "It was \(daily.genre)", isRight: guess?.genreRight == true)
                }
                RevealedDetails(card: daily.card)
            }
            .padding(14)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.panel)
        .clipShape(.rect(cornerRadius: 34, style: .continuous))
    }

    private func mark(_ text: String, right: LocalizedStringKey, wrong: LocalizedStringKey, isRight: Bool) -> some View {
        Label(isRight ? right : wrong, systemImage: isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 8)
            .foregroundStyle(isRight ? .green : .red)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background((isRight ? Color.green : .red).opacity(0.15), in: .capsule)
            .accessibilityLabel(isRight ? "\(text), you were right" : "\(text), you were wrong")
    }
}
