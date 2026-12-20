import SwiftUI

struct SearchView: View {
    @State private var query = ""
    @State private var channels: [Claim] = []
    @State private var videos: [Claim] = []
    @State private var error: Error?
    @State private var attempt = 0
    @State private var nothingFound = false
    @State private var path: [Route] = []
    @Environment(HiddenChannels.self) private var hidden
    @Environment(OdyseeStatus.self) private var odysee

    private var shownChannels: [Claim] { channels.filter { !hidden.contains($0.claimId) } }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 40) {
                    // Inside the scroll view, not an overlay: an overlay on top of the results was out of the
                    // remote's reach, so Try Again couldn't be selected.
                    if let error {
                        Group {
                            if odysee.seemsGone {
                                OdyseeGoneView(since: odysee.unreachableSince) { attempt += 1 }
                            } else {
                                ProblemView(error: error) { attempt += 1 }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .focusSection()
                    }
                    if !shownChannels.isEmpty {
                        Text("Channels").font(.title3.bold()).padding(.horizontal, 80).accessibilityAddTraits(.isHeader)
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 40) {
                                ForEach(shownChannels) { channel in
                                    NavigationLink(value: Route.channel(ChannelSummary(channel))) { ChannelCard(channel: ChannelSummary(channel)) }
                                        .buttonStyle(LiftButtonStyle())
                                }
                            }
                            .padding(.horizontal, 80)
                            .padding(.vertical, 20)
                        }
                        .scrollClipDisabled()
                    }
                    if !videos.isEmpty {
                        if !shownChannels.isEmpty {
                            Text("Videos").font(.title3.bold()).padding(.horizontal, 80).accessibilityAddTraits(.isHeader)
                        }
                        VideoGrid(videos: videos)
                            .padding(.horizontal, 80)
                    }
                }
            }
            .overlay {
                if nothingFound {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Videos and channels")
            .task(id: "\(attempt)|\(query)") { await search() }
            .routeDestinations()
        }
        .environment(\.navigate, .on($path))
    }

    private func search() async {
        // A new query clears the last problem straight away rather than after the next successful search.
        nothingFound = false
        error = nil
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // Odysee's search engine needs at least 3 characters.
        guard text.count >= 3 else {
            channels = []
            videos = []
            error = nil
            return
        }
        // Debounce: typing on the Siri Remote is slow, so wait for a pause before hitting the network
        // (each search is four requests, and Odysee rate-limits bursts).
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        do {
            let api = OdyseeAPI()
            async let foundChannels = api.searchChannels(text)
            async let foundVideos = api.search(text)
            (channels, videos) = try await (foundChannels, foundVideos)
            error = nil
        } catch where Task.isCancelled {
            // URLSession reports cancellation as URLError.cancelled, not CancellationError.
            return
        } catch {
            self.error = error
            return
        }
        // Mid-word queries often match nothing; only say so once the viewer has paused for a while.
        guard channels.isEmpty, videos.isEmpty else { return }
        try? await Task.sleep(for: .seconds(2))
        if !Task.isCancelled { nothingFound = true }
    }
}
