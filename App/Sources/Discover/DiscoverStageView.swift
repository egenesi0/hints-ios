import HintsCore
import SwiftUI

struct DiscoverStageView: View {
    @Environment(AppModel.self) private var app
    @State private var command: SwipeDirection?
    @State private var showsGems = false
    @State private var showsMoods = false

    private var model: DiscoverModel { app.discover }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                LargeTitleHeader(title: "Discover") { sourceMenu }
                    .padding(.horizontal, 20)
                if let card = model.current {
                    if model.isOffline { offlineBanner }
                    stage(card)
                } else {
                    emptyState
                }
            }
            .frame(maxWidth: 560, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity)
            .background(Color.screen)
            .hiddenInlineTitle("Discover")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Hidden gems", systemImage: "slider.horizontal.3") { showsGems = true }
                        .popover(isPresented: $showsGems) { HiddenGemPicker() }
                    Button("Undo", systemImage: "arrow.uturn.backward") { model.undo() }
                        .disabled(model.undoStack.isEmpty)
                }
            }
            .onChange(of: app.player.isPlaying, initial: true) { _, isPlaying in
                model.hum.resting = isPlaying ? .listening : .idle
            }
            .sheet(isPresented: $showsMoods) { MoodPicker() }
        }
    }

    // MARK: Header

    private var sourceMenu: some View {
        Menu {
            Picker("Songs from", selection: Binding(get: { model.mood }, set: { model.restart(mood: $0) })) {
                Label("For you", systemImage: "sparkles").tag(MoodDeck?.none)
                ForEach(app.moods) { mood in
                    Label(mood.localizedTitle, systemImage: mood.iconName).tag(Optional(mood))
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(subtitle).multilineTextAlignment(.leading)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.secondary)
        }
        .accessibilityLabel(Text("Songs from: \(subtitle)"))
    }

    private var subtitle: String {
        var parts = [model.sourceName]
        // Honest about the bundled songs, except in the pictures CI takes.
        if app.isDemo, !Launch.isDemo { parts.append(String(localized: "demo songs")) }
        if !model.queue.isEmpty { parts.append(String(localized: "\(model.queue.count) left today")) }
        return parts.joined(separator: " · ")
    }

    private var offlineBanner: some View {
        HStack {
            Label("You're offline", systemImage: "wifi.slash")
            Spacer()
            Button("Try Again") { model.retry() }.fontWeight(.semibold)
        }
        .font(.footnote)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.panel, in: .rect(cornerRadius: 14))
        .padding(.horizontal, 16)
    }

    // MARK: Card

    private func stage(_ card: SongCard) -> some View {
        VStack(spacing: 20) {
            ZStack(alignment: .top) {
                if model.queue.count > 1 {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(Color.panel)
                        .overlay { RoundedRectangle(cornerRadius: 34, style: .continuous).fill(.black.opacity(0.12)) }
                        .padding(.horizontal, 14)
                        .offset(y: 12)
                }
                SwipeableCardView(command: $command, haptics: app.haptics, onSwipe: model.swipe) {
                    CardContentView(card: card, cluesShown: model.cluesShown, isRevealed: model.isRevealed, onReveal: model.reveal)
                        .onTapGesture { model.showClue() }
                }
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: "Like") { command = .right }
                .accessibilityAction(named: "Pass") { command = .left }
                .accessibilityAction(named: "Snooze") { command = .up }
                .accessibilityAction(named: "Next clue") { model.showClue() }
                .accessibilityAction(named: "Reveal") { model.reveal() }
                .id(card.id)
                .transition(.identity)
            }
            .frame(maxHeight: 470)
            .overlay(alignment: .topTrailing) {
                if !model.isRevealed {
                    // Her feet are at 206 of her 220-point grid, so this stands her on the edge.
                    HumView(mood: model.hum.mood, size: 88, showsShadow: false)
                        .offset(x: -24, y: -82)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: model.isRevealed)
            .padding(.horizontal, 16)
            .zIndex(1)

            SwipeActionButtons { command = $0 }
        }
        .padding(.bottom, 14)
    }

    // MARK: Nothing to swipe

    @ViewBuilder
    private var emptyState: some View {
        if model.isOffline {
            HumMessage(mood: .offline, title: "Hum lost the signal", message: "Check your connection. Your Crate still works offline.") {
                Button { model.retry() } label: { PrimaryLabel(title: "Try Again") }.primaryButton()
            }
        } else if model.isExhausted {
            HumMessage(mood: .sleeping, title: "You're all caught up", message: "Hum has run out of songs for today. Wake her up with a different mood.") {
                Button { showsMoods = true } label: { PrimaryLabel(title: "Pick a Mood") }.primaryButton()
                Button { showsGems = true } label: {
                    Text("Dig for Hidden Gems").font(.headline).frame(maxWidth: .infinity, minHeight: 24)
                }
                .secondaryButton()
                .controlSize(.large)
            }
        } else {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color.panel)
                .overlay { HumMessage(mood: .curious, title: "Finding music for you…", size: 170) { EmptyView() } }
                .frame(maxHeight: 470)
                .padding(.horizontal, 16)
        }
    }
}
