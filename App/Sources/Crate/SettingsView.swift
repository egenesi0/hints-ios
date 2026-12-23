import HintsCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var showsTestTools = false
    @State private var asksToReset = false

    var body: some View {
        @Bindable var settings = app.settings
        NavigationStack {
            Form {
                Section("Listening") {
                    Picker("Open songs in", selection: $settings.service) {
                        ForEach(MusicService.allCases) { Text($0.localizedName).tag($0) }
                    }
                    Toggle("Auto-play previews", isOn: $settings.autoplay)
                    Toggle("Haptics", isOn: $settings.haptics)
                }
                Section {
                    Slider(value: $settings.hiddenGem, in: 0...1, step: 0.25) { Text("Hidden gems") }
                } header: {
                    Text("Hidden gems")
                } footer: {
                    Text("Slide right for artists fewer people know.")
                }
                Section {
                    Button("Resurface Snoozed Songs") {
                        app.store.resurfaceSnoozed()
                        app.discover.restart(mood: app.discover.mood)
                    }
                    Button("Reset All History", role: .destructive) { asksToReset = true }
                        .confirmationDialog("Reset all history?", isPresented: $asksToReset, titleVisibility: .visible) {
                            Button("Reset", role: .destructive) { reset() }
                        } message: {
                            Text("This empties your Crate and forgets every swipe and Daily Blind result. It can't be undone.")
                        }
                }
                Section("About") {
                    NavigationLink("Licenses and Data Sources") { LicensesView() }
                    LabeledContent("Version", value: version)
                }
                if showsTestTools { testing }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { showsTestTools = await AppModel.showsTestTools() }
        }
    }

    private var testing: some View {
        @Bindable var settings = app.settings
        return Section {
            Toggle("Demo songs", isOn: app.proxy == nil ? .constant(true) : $settings.wantsDemo)
                .disabled(app.proxy == nil)
                .onChange(of: settings.wantsDemo) {
                    app.discover.restart()
                    Task { await app.daily.reload() }
                }
            NavigationLink("Hum's Moods") { HumTestView() }
            Button("Show Onboarding Again") {
                dismiss()
                Task {
                    // The cover can't open while this sheet is still closing.
                    try? await Task.sleep(for: .seconds(0.7))
                    app.showsOnboarding = true
                    app.player.pause()
                }
            }
            Button("Play Today's Daily Blind Again") {
                UserDefaults.standard.removeObject(forKey: "dailyProgress")
                Task { await app.daily.reload() }
            }
        } header: {
            Text("Testing")
        } footer: {
            Text(app.proxy == nil ? "Only in TestFlight. This build has no server yet, so it plays the songs that come with the app." : "Only in TestFlight.")
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private func reset() {
        app.store.resetHistory()
        UserDefaults.standard.removeObject(forKey: "dailyProgress")
        app.discover.restart()
        Task { await app.daily.reload() }
    }
}

struct LicensesView: View {
    private let font = Bundle.main.url(forResource: "OFL-Syne", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var body: some View {
        List {
            Section("Music data") {
                LabeledContent("Similar artists and tags", value: "Last.fm")
                LabeledContent("Songs, covers and previews", value: "Apple Music")
                LabeledContent("Links to other apps", value: "Odesli")
            }
            Section("Syne, the font of the hints wordmark") {
                Text(font).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Licenses and Data Sources")
        .navigationBarTitleDisplayMode(.inline)
    }
}
