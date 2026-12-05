import SwiftUI

@main
struct TroyApp: App {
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
        }
    }
}
