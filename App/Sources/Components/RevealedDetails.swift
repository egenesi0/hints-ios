import HintsCore
import SwiftUI

/// Title, artist, "Why this?" and the "Open in" buttons.
struct RevealedDetails: View {
    let card: SongCard
    /// Nil hides the badge.
    var clues: Int?

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL

    private var links: ServiceLinks? { app.links(for: card) }
    private var facts: String {
        [card.releaseYear.map(String.init), card.tags.first.map { $0.prefix(1).uppercased() + $0.dropFirst() }]
            .compactMap(\.self).joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .top))
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title).font(.title2.bold()).lineLimit(2)
                    Text(card.artist).foregroundStyle(Color.accentColor)
                    if !facts.isEmpty { Text(facts).font(.footnote).foregroundStyle(.secondary) }
                }
                .accessibilityElement(children: .combine)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                if let clues { badge(clues) }
            }
            .padding(.horizontal, 4)

            // Daily songs are the same for everyone: there is no "why".
            if card.source != .daily { why }

            HStack(spacing: 10) {
                Button { open(app.settings.service) } label: {
                    PrimaryLabel(title: openTitle(app.settings.service), systemImage: "arrow.up.forward.app")
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .primaryButton()
                moreMenu
            }
        }
    }

    private var why: some View {
        HStack(spacing: 14) {
            Image(systemName: "sparkle").foregroundStyle(Color.accentColor).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("Why this?").font(.footnote).foregroundStyle(.secondary)
                Text(ClueBuilder.why(card, likedArtists: app.store.likedArtists.subtracting([card.artistKey])))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.inset, in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var moreMenu: some View {
        Menu {
            ForEach(MusicService.allCases.filter { $0 != app.settings.service }) { service in
                Button(openTitle(service)) { open(service) }
            }
            if let url = Links.share(card, links: links) {
                ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
            }
        } label: {
            Image(systemName: "ellipsis").font(.headline).foregroundStyle(.primary).glassCircle(48)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
    }

    private func badge(_ clues: Int) -> some View {
        Label(clues == 0 ? "No clues" : clues == 1 ? "1 clue" : "\(clues) clues", systemImage: "checkmark")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.green)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.green.opacity(0.18), in: .capsule)
            .fixedSize()
    }

    private func openTitle(_ service: MusicService) -> LocalizedStringKey {
        service == .other ? "Open song page" : "Open in \(service.name)"
    }

    private func open(_ service: MusicService) {
        if let url = Links.url(for: service, card: card, links: links) { openURL(url) }
    }
}
