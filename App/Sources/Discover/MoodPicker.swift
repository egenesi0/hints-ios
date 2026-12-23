import HintsCore
import SwiftUI

struct MoodPicker: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(app.moods) { mood in
                Button {
                    app.discover.restart(mood: mood)
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: mood.iconName).foregroundStyle(Color(hex: mood.accentHex)).frame(width: 30)
                        VStack(alignment: .leading) {
                            Text(mood.localizedTitle).foregroundStyle(.primary)
                            Text(mood.localizedSubtitle).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if app.discover.mood == mood { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                    }
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle("Pick a Mood")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

/// How far from the charts the songs may be.
struct HiddenGemPicker: View {
    @Environment(AppModel.self) private var app
    @State private var value = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hidden gems").font(.headline)
            Slider(value: $value, in: 0...1, step: 0.25) {
                Text("Hidden gems")
            } minimumValueLabel: {
                Image(systemName: "star.fill").accessibilityLabel("Any artist")
            } maximumValueLabel: {
                Image(systemName: "sparkle.magnifyingglass").accessibilityLabel("Small artists")
            }
            .foregroundStyle(.secondary)
            Text("Slide right for artists fewer people know.").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(minWidth: 290)
        .presentationCompactAdaptation(.popover)
        .onAppear { value = app.settings.hiddenGem }
        .onDisappear {
            // New songs once, when the slider is put away, not on every step.
            guard value != app.settings.hiddenGem else { return }
            app.settings.hiddenGem = value
            app.discover.restart(mood: app.discover.mood)
        }
    }
}

extension Color {
    init(hex: String) {
        let value = UInt32(hex.drop { $0 == "#" }, radix: 16) ?? 0
        self.init(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
