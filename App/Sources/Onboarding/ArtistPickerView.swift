import HintsCore
import SwiftUI

struct ArtistPickerView: View {
    @Binding var picks: [String]

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var search = ""
    @State private var hum = HumReactor(resting: .idle)
    @State private var artists: [String]
    @State private var covers: [String: URL] = [:]

    private struct Suggestion: Decodable {
        let name: String
        let album: Int // in Apple's catalog; its cover stands for the artist
    }

    private static let suggested: [Suggestion] = Bundle.main.json("onboarding_artists")

    private static let limit = 5

    /// The picks come first, so they are easy to find when they are changed later.
    init(picks: Binding<[String]>) {
        _picks = picks
        let picked = picks.wrappedValue
        _artists = State(initialValue: picked + Self.suggested.map(\.name).filter { !picked.contains($0) })
    }

    private var results: [String] {
        let key = ArtistKey.make(search)
        return key.isEmpty ? artists : artists.filter { ArtistKey.make($0).contains(key) }
    }

    /// Any artist can be typed, even one that isn't on the list.
    private var typed: String? {
        let name = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let isKnown = artists.contains { ArtistKey.make($0) == ArtistKey.make(name) }
        return name.count < 2 || isKnown ? nil : name
    }

    private var comment: LocalizedStringKey {
        switch picks.count {
        case 0: "Pick a few artists you never skip. Three is enough."
        case 1: "Oh, I know that one! I think. Two more?"
        case 2: "Good ears. One more."
        case 3: "Three already? Great taste. One or two more helps."
        case 4: "Ooh. There's room for one more."
        default: "Perfect. I'll remember those. Probably."
        }
    }

    var body: some View {
        ScrollViewReader { scroll in
            page.task {
                guard Launch.screen == .artistsscrolled else { return }
                // The list can't scroll until it has been laid out.
                try? await Task.sleep(for: .seconds(1))
                scroll.scrollTo(artists[25], anchor: .center)
            }
        }
        .task { await loadCovers() }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 14))
                layout {
                    HumView(mood: hum.mood, size: typeSize.isAccessibilitySize ? 70 : 104)
                    Text(comment)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(Color.panel, in: UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 6, bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous))
                }
                Text("Who do you love?").font(.title.bold()).accessibilityAddTraits(.isHeader)
                SearchField(prompt: "Search artists", text: $search) { if let typed { add(typed) } }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 150 : 96), spacing: 14, alignment: .top)], spacing: 20) {
                    if let typed {
                        Button { add(typed) } label: { ArtistCircle(name: typed, isPicked: false, symbol: "plus") }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add \(typed)")
                    }
                    ForEach(results, id: \.self) { name in
                        let isPicked = picks.contains(name)
                        Button { toggle(name) } label: { ArtistCircle(name: name, isPicked: isPicked, cover: covers[name]) }
                            .buttonStyle(.plain)
                            .disabled(!isPicked && picks.count >= Self.limit)
                            .accessibilityAddTraits(isPicked ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func loadCovers() async {
        var found: [Int: URL]?
        for attempt in 0..<3 where found == nil {
            // A weak connection often works a moment later. Cancelled when the screen closes.
            if attempt > 0 { try? await Task.sleep(for: .seconds(2)) }
            guard !Task.isCancelled else { return }
            found = try? await ArtistCovers.covers(albums: Self.suggested.map(\.album))
        }
        guard let found else { return }
        for artist in Self.suggested { covers[artist.name] = found[artist.album] }
        for name in picks where covers[name] == nil { covers[name] = try? await ArtistCovers.cover(artist: name) }
    }

    private func toggle(_ name: String) {
        if let index = picks.firstIndex(of: name) {
            picks.remove(at: index)
        } else {
            picks.append(name)
            hum.react(.like)
            app.haptics.clue()
        }
    }

    private func add(_ name: String) {
        guard picks.count < Self.limit else { return }
        artists.insert(name, at: 0)
        search = ""
        toggle(name)
        Task { covers[name] = try? await ArtistCovers.cover(artist: name) }
    }
}

private struct ArtistCircle: View {
    let name: String
    let isPicked: Bool
    var symbol: String?
    var cover: URL?

    /// Dark enough for white text, and the same on every launch.
    private var color: Color {
        let colors = ["#1E3557", "#6E2C44", "#26454F", "#3B5A3F", "#4B3C78", "#8A4B1E"]
        return Color(hex: colors[name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % colors.count])
    }

    var body: some View {
        VStack(spacing: 8) {
            Circle()
                .fill(color)
                .overlay {
                    Group {
                        if let symbol { Image(systemName: symbol) } else { Text(name.prefix(1).uppercased()) }
                    }
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                }
                .overlay {
                    // The letter shows until the cover arrives, and stays when there is none.
                    AsyncImage(url: cover, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                    }
                }
                .clipShape(.circle)
                .padding(5)
                .overlay { if isPicked { Circle().strokeBorder(Color.accentColor, lineWidth: 3) } }
                .overlay(alignment: .bottomTrailing) {
                    if isPicked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.accentInk)
                            .frame(width: 28, height: 28)
                            .background(Color.accentColor, in: .circle)
                    }
                }
                .frame(width: 96, height: 96)
            Text(name).font(.footnote).multilineTextAlignment(.center).lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}
