import SwiftUI

struct HomeView: View {
    @State private var shelves: [Shelf] = []
    @State private var error: Error?
    @State private var loading = true
    @State private var playing: Claim?
    @State private var attempt = 0
    @State private var path: [ChannelSummary] = []
    @Environment(HiddenChannels.self) private var hidden

    struct Shelf: Identifiable {
        let category: HomeCategory
        let videos: [Claim]
        var id: String { category.id }
    }

    var body: some View {
        NavigationStack(path: $path) { rows }
    }

    private var rows: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 48) {
                ForEach(shelves) { shelf in
                    let videos = shelf.videos.filter(hidden.allows)
                    if !videos.isEmpty {
                        VStack(alignment: .leading, spacing: 20) {
                            Text(shelf.category.label)
                                .font(.title3.bold())
                                .padding(.horizontal, 80)
                                .accessibilityAddTraits(.isHeader)
                            VideoShelf(videos: videos, playing: $playing, openChannel: .pushing(onto: $path))
                        }
                    }
                }
            }
            .padding(.vertical, 40)
        }
        .overlay {
            if let error {
                ProblemView(error: error) { attempt += 1 }
            } else if shelves.isEmpty, loading {
                ProgressView()
            }
        }
        .task(id: attempt) { await load() }
        .navigationDestination(for: ChannelSummary.self) { ChannelView(channel: $0) }
        .fullScreenCover(item: $playing) { PlayerView(claim: $0) }
    }

    /// Fills every row up front, a few requests at a time, and shows each row as soon as it arrives.
    /// Loading per row inside the lazy stack lost rows: their tasks were cancelled or never retried.
    private func load() async {
        error = nil
        loading = true
        defer { loading = false }
        let api = OdyseeAPI()
        let categories: [HomeCategory]
        do {
            categories = try await api.homeCategories()
        } catch where Task.isCancelled {
            // URLSession reports cancellation as URLError.cancelled, not CancellationError.
            return
        } catch {
            self.error = error
            return
        }

        var loaded: [String: [Claim]] = [:]
        var finished: Set<String> = []
        var lastError: Error?
        await withTaskGroup(of: (String, Result<[Claim], Error>).self) { group in
            var pending = categories[...]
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
                finished.insert(id)
                switch result {
                case .success(let videos): loaded[id] = videos
                case .failure(let error): lastError = error
                }
                // Only show rows whose earlier rows are done, so a late row never pushes the others down mid-scroll.
                shelves = categories.prefix { finished.contains($0.id) }.compactMap { category in
                    loaded[category.id].flatMap { $0.isEmpty ? nil : Shelf(category: category, videos: $0) }
                }
            }
        }
        if shelves.isEmpty, let lastError, !Task.isCancelled {
            error = lastError
        }
    }
}

struct VideoShelf: View {
    let videos: [Claim]
    @Binding var playing: Claim?
    var openChannel: Binding<ChannelSummary?>?

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 40) {
                ForEach(videos) { VideoButton(video: $0, playing: $playing, openChannel: openChannel) }
            }
            .padding(.horizontal, 80)
            .padding(.vertical, 20)
        }
        .scrollClipDisabled()
    }
}
