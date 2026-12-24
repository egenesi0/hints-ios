import SwiftUI

/// A search box inside a page, where the system's own would sit above the big title.
struct SearchField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    var onSubmit: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.secondary)
            }
        }
        .font(.body) // a list header would make it bold
        .fontWeight(.regular)
        .padding(.horizontal, 16)
        .frame(minHeight: 46)
        .background(Color.panel, in: .capsule)
    }
}
