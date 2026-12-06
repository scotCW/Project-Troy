import SwiftUI

@main
struct TroyApp: App {
    @State private var hidden = HiddenChannels()

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house") }
                SearchView()
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                AboutView()
                    .tabItem { Label("About", systemImage: "info.circle") }
            }
            .environment(hidden)
        }
    }
}
