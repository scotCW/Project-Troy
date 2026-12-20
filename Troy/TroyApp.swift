import SwiftUI

@main
struct TroyApp: App {
    @State private var hidden: HiddenChannels
    @State private var history: WatchHistory
    @State private var layout: HomeLayout
    @State private var odysee: OdyseeStatus

    init() {
        // Only the UI tests pass this launch argument, so each test starts from a fresh install's state.
        // Cleared before the stores below read their saved data.
        if UserDefaults.standard.bool(forKey: "TroyResetForTests") {
            for key in HiddenChannels.storedKeys + WatchHistory.storedKeys + HomeLayout.storedKeys + OdyseeStatus.storedKeys {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        // Also only from the UI tests: Odysee first failed 7 hours ago and every request now fails, so the
        // next one shows the shutdown notice.
        if UserDefaults.standard.bool(forKey: "TroySimulateOutage") {
            OdyseeAPI.simulateOutage = true
            UserDefaults.standard.set(Date.now.addingTimeInterval(-7 * 60 * 60), forKey: OdyseeStatus.storedKeys[0])
        }
        _hidden = State(initialValue: HiddenChannels())
        _history = State(initialValue: WatchHistory())
        _layout = State(initialValue: HomeLayout())
        let odysee = OdyseeStatus()
        OdyseeStatus.current = odysee
        _odysee = State(initialValue: odysee)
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
            .environment(odysee)
        }
    }
}
