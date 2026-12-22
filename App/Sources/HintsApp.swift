import SwiftUI

@main
struct HintsApp: App {
    @State private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if Launch.screen == .hum { NavigationStack { HumTestView() } } else { RootTabView() }
            }
            .environment(app)
            .task { await app.start() }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background: app.player.pause()
                case .active: Task { await app.daily.refreshIfNewDay() }
                default: break
                }
            }
        }
    }
}
