import SwiftUI

/// The first TestFlight build: Hum on a real iPhone. Later this moves behind
/// Settings > Testing, which only TestFlight builds show.
struct HumTestView: View {
    @State private var hum = HumReactor(resting: .listening)

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    HumView(mood: hum.mood, size: 240, label: "Hum")
                    reactions
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(HumMood.allCases) { mood in
                            tile(mood)
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Hum")
        }
    }

    private var reactions: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 12) {
            Button("Pass") { hum.react(.pass) }
            Button("Later") { hum.react(.sleeping) }
            Button("Clue") { hum.react(.curious) }
            Button("Like") { hum.react(.like) }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    private func tile(_ mood: HumMood) -> some View {
        VStack(spacing: 12) {
            HumView(mood: mood, size: 110)
            Text(mood.rawValue.capitalized).font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 26))
    }
}

#Preview {
    HumTestView()
}
