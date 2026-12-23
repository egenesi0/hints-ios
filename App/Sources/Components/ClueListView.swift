import HintsCore
import SwiftUI

struct ClueListView: View {
    let clues: [Clue]
    let shown: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                Text("Clues").fontWeight(.semibold)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(shown < clues.count ? "\(shown) of \(clues.count) · tap the card for more" : "\(shown) of \(clues.count)")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                    let isShown = index < shown
                    HStack(spacing: 14) {
                        Image(systemName: isShown ? clue.symbol : "lock.fill")
                            .foregroundStyle(isShown ? Color.accentColor : Color(.tertiaryLabel))
                            .frame(width: 22)
                        Text(isShown ? clue.text : String(localized: "Locked"))
                            .foregroundStyle(isShown ? .primary : .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .frame(minHeight: 46)
                    .overlay(alignment: .top) {
                        if index > 0 { Divider().padding(.leading, 50) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .background(Color.inset, in: .rect(cornerRadius: 16, style: .continuous))
        }
        .animation(.easeOut(duration: 0.2), value: shown)
    }
}
