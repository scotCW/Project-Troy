import SwiftUI

struct HomeView: View {
    @State private var categories: [HomeCategory] = []
    @State private var videos: [String: [Claim]] = [:]
    /// Rows whose videos have loaded (or failed); a row only appears once every row above it is done.
    @State private var finished: Set<String> = []
    @State private var error: Error?
    @State private var loading = true
    @State private var attempt = 0
    @State private var path: [Route] = []
    @Environment(HiddenChannels.self) private var hidden
    @Environment(WatchHistory.self) private var history
    @Environment(HomeLayout.self) private var layout
    @Environment(OdyseeStatus.self) private var odysee

    /// Reloads when retried, when the categories arrive, and when Settings changes which rows are shown.
    private struct LoadKey: Hashable {
        let attempt: Int
        let rows: [String]
        let haveCategories: Bool
    }

    var body: some View {
        NavigationStack(path: $path) { rows }
            .environment(\.navigate, .on($path))
    }

    private var resuming: [Claim] {
        Array(history.continueWatching.map(\.video).filter(hidden.allows).prefix(20))
    }

    /// The rows to draw, in the viewer's order, stopping at the first one still loading,
    /// so a late row never pushes the others down mid-scroll.
    private var visibleRows: [HomeLayout.Row] {
        let known = Set(categories.map(\.id))
        var visible: [HomeLayout.Row] = []
        for row in layout.shown {
            if row.id == HomeLayout.continueWatching.id {
                visible.append(row)
                continue
            }
            guard known.contains(row.id) else { continue }
            guard finished.contains(row.id) else { break }
            visible.append(row)
        }
        return visible
    }

    private func shelfVideos(_ row: HomeLayout.Row) -> [Claim] {
        row.id == HomeLayout.continueWatching.id ? resuming : (videos[row.id] ?? []).filter(hidden.allows)
    }

    private var rows: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 48) {
                ForEach(visibleRows) { row in
                    let shelf = shelfVideos(row)
                    if !shelf.isEmpty {
                        VStack(alignment: .leading, spacing: 20) {
                            shelfTitle(row.label)
                            if row.id == HomeLayout.continueWatching.id {
                                VideoShelf(videos: shelf) { history.removeFromContinueWatching($0.claimId) }
                            } else {
                                VideoShelf(videos: shelf)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 40)
        }
        .overlay {
            if !layout.showsAnything {
                ContentUnavailableView("Home Is Empty", systemImage: "house",
                                       description: Text("Every row on Home is turned off. Turn some on in Settings."))
            } else if let error {
                if odysee.seemsGone {
                    OdyseeGoneView(since: odysee.unreachableSince) { retry() }
                } else {
                    ProblemView(error: error) { retry() }
                }
            } else if loading, visibleRows.allSatisfy({ shelfVideos($0).isEmpty }) {
                ProgressView()
            } else if !loading, visibleRows.allSatisfy({ shelfVideos($0).isEmpty }) {
                ContentUnavailableView("Nothing to Show", systemImage: "house",
                                       description: Text("The rows turned on in Settings have nothing to show right now."))
            }
        }
        .task(id: LoadKey(attempt: attempt, rows: layout.shown.map(\.id), haveCategories: !categories.isEmpty)) { await load() }
        .routeDestinations()
    }

    private func retry() {
        categories = []
        videos = [:]
        finished = []
        attempt += 1
    }

    private func shelfTitle(_ title: String) -> some View {
        Text(title)
            .font(.title3.bold())
            .padding(.horizontal, 80)
            .accessibilityAddTraits(.isHeader)
    }

    private func load() async {
        error = nil
        guard !categories.isEmpty else {
            loading = true
            do {
                let loaded = try await OdyseeAPI().homeCategories()
                layout.merge(loaded)
                // Changes the load key, so this runs again and fills the rows.
                categories = loaded
            } catch where Task.isCancelled {
                // URLSession reports cancellation as URLError.cancelled, not CancellationError.
            } catch {
                self.error = error
                loading = false
            }
            return
        }
        await fill()
    }

    /// Loads the rows that are turned on and not loaded yet, a few requests at a time, in the viewer's order.
    /// Loading per row inside the lazy stack lost rows: their tasks were cancelled or never retried.
    private func fill() async {
        let wanted = layout.arrange(categories).filter { !finished.contains($0.id) }
        guard !wanted.isEmpty else {
            loading = false
            return
        }
        loading = true
        let api = OdyseeAPI()
        var lastError: Error?
        await withTaskGroup(of: (String, Result<[Claim], Error>).self) { group in
            var pending = wanted[...]
            var running = 0
            while true {
                while running < 4, let category = pending.popFirst() {
                    let id = category.id
                    group.addTask {
                        do { return (id, .success(try await api.videos(for: category))) }
                        catch { return (id, .failure(error)) }
                    }
                    running += 1
                }
                guard let (id, result) = await group.next() else { break }
                running -= 1
                // A cancelled request isn't a result: the row loads again on the next pass.
                guard !Task.isCancelled else { continue }
                switch result {
                case .success(let loaded): videos[id] = loaded
                case .failure(let error): lastError = error
                }
                finished.insert(id)
            }
        }
        guard !Task.isCancelled else { return }
        loading = false
        if visibleRows.allSatisfy({ shelfVideos($0).isEmpty }), let lastError {
            error = lastError
        }
    }
}

struct VideoShelf: View {
    let videos: [Claim]
    var remove: ((Claim) -> Void)?

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 40) {
                ForEach(videos) { VideoButton(video: $0, remove: remove) }
            }
            .padding(.horizontal, 80)
            .padding(.vertical, 20)
        }
        .scrollClipDisabled()
    }
}
