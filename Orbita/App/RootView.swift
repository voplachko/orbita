import SwiftUI
import OrbitaEngine

/// Top-level tabs, Docs/04_SCREEN_MAP.md §1.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        TabView(selection: $model.selectedTab) {
            Tab("Главная", systemImage: "house", value: AppTab.home) {
                HomeView()
            }
            Tab("Spaces", systemImage: "square.stack.3d.up", value: AppTab.spaces) {
                SpacesListView()
            }
            Tab("Timeline", systemImage: "calendar.day.timeline.left", value: AppTab.timeline) {
                MoneyTimelineView()
            }
            Tab("Профиль", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView()
            }
        }
    }
}

#Preview("Root · light") {
    RootView()
        .environment(AppModel.preview())
}

#Preview("Root · dark") {
    RootView()
        .environment(AppModel.preview())
        .preferredColorScheme(.dark)
}
