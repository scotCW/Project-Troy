import SwiftUI

/// Everything Troy keeps on this Apple TV between launches, and a way to change or undo each of it here:
/// Home's rows, watch history (and whether it's recorded), hidden channels, and Erase All Data.
struct SettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 60) {
                Text("Settings").font(.largeTitle.bold())
                HomeScreenSettings()
                WatchHistorySettings()
                HiddenChannelSettings()
                EraseAllSettings()
            }
            .frame(maxWidth: 1200, alignment: .leading)
            .padding(80)
        }
    }
}

/// Home's rows: turn each on or off and move it. tvOS has no drag to reorder, so each row opens a short menu.
private struct HomeScreenSettings: View {
    @Environment(HomeLayout.self) private var layout
    @State private var editing: HomeLayout.Row?
    @State private var resetting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InfoSection(title: "Home Screen", text: "Choose which rows Home shows, and in what order. Select a row to turn it off or move it.")
            ForEach(Array(layout.rows.enumerated()), id: \.element.id) { index, row in
                let on = layout.isOn(row.id)
                Button { editing = row } label: {
                    HStack(spacing: 24) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        Text(row.label)
                        Spacer()
                        Text(on ? "On" : "Off").foregroundStyle(.secondary)
                    }
                    .frame(width: 900)
                }
                .padding(.horizontal, 24)
                .accessibilityLabel("\(row.label), \(on ? "on" : "off")")
                .accessibilityValue("Row \(index + 1) of \(layout.rows.count)")
                .accessibilityHint("Turns it off or on, or moves it")
            }
            HStack(spacing: 30) {
                // Always shown: a button vanishing as it's selected would drop focus.
                Button("Turn All Off", systemImage: "eye.slash") { layout.setAll(on: false) }
                Button("Turn All On", systemImage: "eye") { layout.setAll(on: true) }
                Button("Reset", systemImage: "arrow.counterclockwise") { resetting = true }
            }
            .padding(.horizontal, 24)
        }
        .confirmationDialog(editing?.label ?? "", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } }),
                            titleVisibility: .visible, presenting: editing) { row in
            let index = layout.rows.firstIndex { $0.id == row.id } ?? 0
            Button(layout.isOn(row.id) ? "Turn Off" : "Turn On") { layout.set(row.id, on: !layout.isOn(row.id)) }
            if index > 0 {
                Button("Move Up") { layout.move(row.id, .up) }
                Button("Move to Top") { layout.move(row.id, .top) }
            }
            if index < layout.rows.count - 1 {
                Button("Move Down") { layout.move(row.id, .down) }
                Button("Move to Bottom") { layout.move(row.id, .bottom) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Reset Home?", isPresented: $resetting, titleVisibility: .visible) {
            Button("Reset Home", role: .destructive) { layout.reset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All rows are turned on, in Odysee's order.")
        }
    }
}

private struct WatchHistorySettings: View {
    @Environment(WatchHistory.self) private var history
    @State private var confirming = false

    var body: some View {
        @Bindable var history = history
        VStack(alignment: .leading, spacing: 20) {
            InfoSection(title: "Watch History", text: summary)
            Toggle("Record Watch History", isOn: $history.isRecording)
                .frame(width: 900)
                .padding(.horizontal, 24)
            if !history.entries.isEmpty {
                Button("Clear Watch History", systemImage: "trash") { confirming = true }
                    .padding(.horizontal, 24)
                    .confirmationDialog("Clear your watch history?", isPresented: $confirming, titleVisibility: .visible) {
                        Button("Clear Watch History", role: .destructive) { history.clear() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Continue Watching, resume points and watched marks are removed from this Apple TV.")
                    }
            }
        }
    }

    private var summary: String {
        let about = history.isRecording
            ? "Troy remembers what you've watched and where you stopped, so you can pick up where you left off. It's kept on this Apple TV only."
            : "Troy isn't recording what you watch. What it already has stays until you clear it."
        switch history.entries.count {
        case 0: return about + (history.isRecording ? " Nothing yet." : "")
        case 1: return about + " 1 video so far."
        case let count: return about + " \(count) videos so far."
        }
    }
}

private struct HiddenChannelSettings: View {
    @Environment(HiddenChannels.self) private var hidden

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InfoSection(title: "Hidden Channels", text: hidden.titles.isEmpty
                ? "You haven't hidden any channels. To hide one, open one of its videos, or hold select on a video in a list."
                : "Videos from these channels don't appear in Troy. Select one to show it again.")
            let channels = hidden.titles.sorted { $0.value.localizedStandardCompare($1.value) == .orderedAscending }
            ForEach(channels, id: \.key) { id, title in
                Button("Show \(title)", systemImage: "eye") { hidden.show(id) }
                    .padding(.horizontal, 24)
            }
            if channels.count > 1 {
                Button("Show All Hidden Channels", systemImage: "eye.circle") { hidden.showAll() }
                    .padding(.horizontal, 24)
            }
        }
    }
}

/// Puts Troy back the way it was when first installed.
private struct EraseAllSettings: View {
    @Environment(HomeLayout.self) private var layout
    @Environment(WatchHistory.self) private var history
    @Environment(HiddenChannels.self) private var hidden
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InfoSection(title: "Erase All Data", text: "Puts Troy back the way it was when it was first installed: Home's rows and order are reset, watch history is cleared and recorded again, hidden channels are shown again, and saved images and pages are removed.")
            Button("Erase All Data", systemImage: "trash") { confirming = true }
                .padding(.horizontal, 24)
                .confirmationDialog("Erase all of Troy's data?", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Erase All Data", role: .destructive) { eraseAll() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This can't be undone.")
                }
        }
    }

    private func eraseAll() {
        layout.eraseAll()
        history.eraseAll()
        hidden.eraseAll()
        // Troy's requests go through the shared session, which also keeps a disk cache between launches.
        URLCache.shared.removeAllCachedResponses()
        Thumbnail.clearCache()
    }
}
