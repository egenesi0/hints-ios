import SwiftUI

struct RootTabView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        tabs(selection: $app.tab)
            .overlay { if app.hidesTabs { Color.screen.ignoresSafeArea() } }
            .onChange(of: app.tab) { app.playCurrentTab() }
            .fullScreenCover(isPresented: $app.showsOnboarding) {
                OnboardingView().environment(app)
            }
    }

    @ViewBuilder
    private func tabs(selection: Binding<AppTab>) -> some View {
        if #available(iOS 18, *) {
            TabView(selection: selection) {
                Tab("Discover", systemImage: "square.stack.fill", value: AppTab.discover) { DiscoverStageView() }
                Tab("Daily", systemImage: "calendar", value: AppTab.daily) { DailyView() }
                Tab("Crate", systemImage: "tray.full.fill", value: AppTab.crate) { CrateView() }
            }
        } else {
            TabView(selection: selection) {
                DiscoverStageView().tabItem { Label("Discover", systemImage: "square.stack.fill") }.tag(AppTab.discover)
                DailyView().tabItem { Label("Daily", systemImage: "calendar") }.tag(AppTab.daily)
                CrateView().tabItem { Label("Crate", systemImage: "tray.full.fill") }.tag(AppTab.crate)
            }
        }
    }
}
