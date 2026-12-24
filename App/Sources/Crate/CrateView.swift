import HintsCore
import SwiftUI

struct CrateView: View {
    @Environment(AppModel.self) private var app
    @State private var filter: String?
    @State private var search = Launch.screen == .cratesearch ? "mo" : ""
    @State private var opened: SwipeRecord?
    /// The last song taken out, while it can still be put back.
    @State private var removed: SwipeRecord?
    @State private var showsSettings = [.settings, .yourartists].contains(Launch.screen)
    @State private var canSavePlaylist = false
    @State private var hasSaved = PlaylistExporter.hasExported
    @State private var isSaving = false
    @State private var notice: String?
    /// The big title has scrolled away, so the bar shows the name instead.
    @State private var isTitleGone = false
    @State private var titleHeight: CGFloat = 60

    private var records: [SwipeRecord] {
        app.store.crate.filter { record in
            (filter.map { record.tags.contains($0) } ?? true)
                && SongSearch.matches(search, title: record.cachedTitle, artist: record.cachedArtist)
        }
    }

    /// A short list is quicker to read than to search.
    private var showsSearch: Bool { app.store.crate.count >= 10 || !search.isEmpty }

    /// The most common tags in the Crate.
    private var filters: [String] {
        var counts: [String: Int] = [:]
        for record in app.store.crate { for tag in record.tags { counts[tag, default: 0] += 1 } }
        return counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(8).map(\.key)
    }

    var body: some View {
        NavigationStack {
            Group {
                if app.store.crate.isEmpty {
                    VStack(spacing: 14) {
                        LargeTitleHeader(title: "Crate") { EmptyView() }
                            .padding(.horizontal, 20)
                        HumMessage(mood: .idle, title: "Songs you like will land here", message: "Swipe right on a song to keep it.") { EmptyView() }
                    }
                } else {
                    list
                }
            }
            .background(Color.screen)
            .safeAreaInset(edge: .bottom) { undoBar }
            .animation(.easeInOut(duration: 0.25), value: removed?.songID)
            .navigationTitle("Crate")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Crate")
                        .font(.headline)
                        .opacity(isTitleGone && !app.store.crate.isEmpty ? 1 : 0)
                        .animation(.easeInOut(duration: 0.2), value: isTitleGone)
                        // The big title is the heading VoiceOver reads.
                        .accessibilityHidden(true)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    exportMenu
                    Button("Settings", systemImage: "gearshape") {
                        removed = nil // Reset All History would delete it.
                        showsSettings = true
                    }
                }
            }
            .sheet(item: $opened) { CrateDetail(record: $0) }
            .sheet(isPresented: $showsSettings) { SettingsView() }
            .alert("Apple Music", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("OK") {}
            } message: {
                Text(notice ?? "")
            }
            .task(id: removed?.songID) {
                guard removed != nil, Launch.screen == nil else { return }
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled { removed = nil }
            }
            .task { if Launch.screen == .cratesearch, let first = app.store.crate.first { remove(first) } }
            .task { canSavePlaylist = await PlaylistExporter.isAvailable() }
        }
    }

    private var list: some View {
        ScrollViewReader { scroll in
            songs.task {
                guard Launch.screen == .cratescrolled, let last = records.last else { return }
                // The list can't scroll until it has been laid out.
                try? await Task.sleep(for: .seconds(1))
                scroll.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private var songs: some View {
        List {
            Section {
                ForEach(records) { record in
                    Button { opened = record } label: { CrateRowView(record: record) }
                        .foregroundStyle(.primary)
                        .swipeActions(edge: .trailing) { removeButton(record) }
                        .contextMenu { rowMenu(record) }
                }
                if records.isEmpty { Text("No songs found").foregroundStyle(.secondary) }
            } header: {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    filterRow
                    if showsSearch { SearchField(prompt: "Search your Crate", text: $search) }
                }
                .textCase(nil)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 14, trailing: 0))
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
        .onScroll(past: titleHeight) { isTitleGone = $0 }
        .onChange(of: app.store.crate.count) {
            if let filter, !filters.contains(filter) { self.filter = nil }
        }
    }

    // MARK: One song

    @ViewBuilder
    private func rowMenu(_ record: SwipeRecord) -> some View {
        let card = record.card, links = app.links(for: card)
        if let url = Links.url(for: app.settings.service, card: card, links: links) {
            Link(destination: url) { Label(app.settings.service.openTitle, systemImage: "arrow.up.forward.app") }
        }
        if let url = Links.share(card, links: links) {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
        removeButton(record)
    }

    private func removeButton(_ record: SwipeRecord) -> some View {
        Button("Remove", systemImage: "trash", role: .destructive) { remove(record) }
    }

    private func remove(_ record: SwipeRecord) {
        app.store.removeFromCrate(record)
        removed = record
        AccessibilityNotification.Announcement(String(localized: "Removed “\(record.cachedTitle)”")).post()
    }

    @ViewBuilder
    private var undoBar: some View {
        if let record = removed {
            HStack(spacing: 12) {
                Text("Removed “\(record.cachedTitle)”").lineLimit(2)
                Spacer(minLength: 0)
                Button("Undo") {
                    app.store.returnToCrate(record)
                    removed = nil
                }
                .fontWeight(.semibold)
            }
            .font(.subheadline)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(minHeight: 50)
            .glassBar(cornerRadius: 25)
            // Like the tab bar below it, it stops growing before the title no longer fits.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Header

    private var header: some View {
        LargeTitleHeader(title: "Crate") {
            Text(hasSaved ? "\(app.store.crate.count) liked · saved to “hints” in Apple Music" : "\(app.store.crate.count) liked")
                // Not `.secondary`: a list header is secondary already, and twice is too faint.
                .foregroundStyle(Color(.secondaryLabel))
        }
        // A list header is grey unless told otherwise.
        .foregroundStyle(Color(.label))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
        .modifier(TitleGoneBeforeiOS18(isGone: $isTitleGone))
        .padding(.leading, 4)
        .padding(.trailing, 112) // Hum's place
        .overlay(alignment: .bottomTrailing) {
            // Her feet are at 206 of her 220-point grid. This stands her on the filter buttons, 14 points below.
            HumView(mood: .idle, size: 88, showsShadow: false)
                .offset(x: -24, y: 14 + 88 * 14 / 220)
        }
    }

    private var filterRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(String(localized: "All"), isOn: filter == nil) { filter = nil }
                ForEach(filters, id: \.self) { tag in
                    chip(tag.capitalizedFirst, isOn: filter == tag) { filter = tag }
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isOn ? .semibold : .regular))
                .foregroundStyle(isOn ? Color(.systemBackground) : .primary)
                .padding(.horizontal, 15)
                .frame(minHeight: 36)
                .background(isOn ? Color.primary : Color.panel, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var exportMenu: some View {
        let cards = app.store.crate.map(\.card)
        return Menu {
            if canSavePlaylist {
                Button("Save to Apple Music", systemImage: "music.note.list") { save(cards) }.disabled(isSaving)
            }
            Button("Copy Tracklist", systemImage: "doc.on.doc") { UIPasteboard.general.string = Links.tracklist(cards) }
            ShareLink(item: shareText) { Label("Share Links", systemImage: "link") }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
        .disabled(cards.isEmpty)
    }

    private var shareText: String {
        app.store.crate.compactMap { record in
            let card = record.card
            return Links.share(card, links: app.links(for: card)).map { "\(card.artist) - \(card.title)\n\($0.absoluteString)" }
        }
        .joined(separator: "\n\n")
    }

    private func save(_ cards: [SongCard]) {
        isSaving = true
        Task {
            do {
                let added = try await PlaylistExporter.save(songIDs: cards.map(\.id))
                notice = added == 0
                    ? String(localized: "Your “hints” playlist is up to date.")
                    : String(localized: "Added \(added) songs to your “hints” playlist.")
            } catch {
                notice = error.localizedDescription
            }
            hasSaved = PlaylistExporter.hasExported
            canSavePlaylist = await PlaylistExporter.isAvailable()
            isSaving = false
        }
    }
}

private extension View {
    /// Tells when a list has scrolled further than a distance. From iOS 18: see TitleGoneBeforeiOS18.
    @ViewBuilder
    func onScroll(past distance: CGFloat, action: @escaping (Bool) -> Void) -> some View {
        if #available(iOS 18, *) {
            onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > distance } action: { _, isPast in action(isPast) }
        } else {
            self
        }
    }
}

/// iOS 17 can't read a list's scroll position, so there the title is gone once its whole header is.
private struct TitleGoneBeforeiOS18: ViewModifier {
    @Binding var isGone: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
        } else {
            content.onAppear { isGone = false }.onDisappear { isGone = true }
        }
    }
}

struct CrateRowView: View {
    let record: SwipeRecord

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: record.card.artworkURL)
                .frame(width: 48, height: 48)
                .clipShape(.rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(record.cachedTitle)
                Text([record.cachedArtist, record.tags.first ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(2)
            Spacer(minLength: 0)
            if record.swipedAt.timeIntervalSinceNow > -86_400 / 4 {
                Text("New").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A liked song, opened from the list. It uses the app's player, and stops it when closed.
struct CrateDetail: View {
    let record: SwipeRecord
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MysteryCoverView(card: record.card, isRevealed: true, player: app.player, onReveal: {})
                    .frame(height: 240)
                RevealedDetails(card: record.card, clues: record.cluesRevealed)
            }
            .padding(16)
            .padding(.top, 14)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            app.player.load(record.card.previewURL, autoplay: false)
            await app.fetchLinks(for: record.card)
        }
        .onDisappear { app.player.pause() }
    }
}
