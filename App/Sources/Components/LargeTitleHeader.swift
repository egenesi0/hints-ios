import SwiftUI

/// "Discover." with the full stop in the accent colour, at the top of the three tabs.
struct LargeTitleHeader<Subtitle: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var subtitle: Subtitle

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(Text(title))\(Text(".").foregroundStyle(Color.accentColor))")
                .font(.largeTitle.bold())
                .accessibilityLabel(Text(title))
                .accessibilityAddTraits(.isHeader)
            subtitle
                .font(.subheadline)
                .foregroundStyle(.secondary)
                // These screens don't scroll, so a huge subtitle would push the song away.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Names the screen for the system, without showing the name twice.
    func hiddenInlineTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
    }
}
