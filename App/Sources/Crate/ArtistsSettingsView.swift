import SwiftUI

/// The artists from onboarding, changed later. Going back without saving keeps the old ones.
struct ArtistsSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var picks: [String]
    private let before: [String]

    init(picks: [String]) {
        before = picks
        _picks = State(initialValue: picks)
    }

    var body: some View {
        ArtistPickerView(picks: $picks)
            .background(Color.screen)
            .navigationTitle("Your Artists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(picks.count < 3 || Set(picks) == Set(before))
                }
            }
    }

    private func save() {
        app.store.setSeeds(picks)
        app.discover.restart(mood: app.discover.mood)
        dismiss()
    }
}
