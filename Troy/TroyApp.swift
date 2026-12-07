import SwiftUI

@main
struct TroyApp: App {
    @State private var hidden: HiddenChannels
    @State private var history: WatchHistory
    @State private var layout: HomeLayout

    init() {
        // Only the UI tests pass this launch argument, so each test starts from a fresh install's state.
        // Cleared before the stores below read their saved data.
        if UserDefaults.standard.bool(forKey: "TroyResetForTests") {
            for key in HiddenChannels.storedKeys + WatchHistory.storedKeys + HomeLayout.storedKeys {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        _hidden = State(initialValue: HiddenChannels())
        _history = State(initialValue: WatchHistory())
        _layout = State(initialValue: HomeLayout())
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house") }
                SearchView()
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                AboutView()
                    .tabItem { Label("About", systemImage: "info.circle") }
            }
            .environment(hidden)
            .environment(history)
            .environment(layout)
        }
    }
}
