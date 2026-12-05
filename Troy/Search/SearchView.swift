import SwiftUI

struct SearchView: View {
    @State private var query = ""
    @State private var channels: [Claim] = []
    @State private var videos: [Claim] = []
    @State private var error: Error?
    @State private var playing: Claim?
    @State private var attempt = 0
    @State private var nothingFound = false

    private let columns = [GridItem(.adaptive(minimum: VideoCard.width), spacing: 40)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 40) {
                    if !channels.isEmpty {
                        Text("Channels").font(.title3.bold()).padding(.horizontal, 80)
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 40) {
                                ForEach(channels) { channel in
                                    NavigationLink(value: channel) { ChannelCard(channel: channel) }
                                        .buttonStyle(LiftButtonStyle())
                                }
                            }
                            .padding(.horizontal, 80)
                            .padding(.vertical, 20)
                        }
                        .scrollClipDisabled()
                    }
                    if !videos.isEmpty {
                        if !channels.isEmpty {
                            Text("Videos").font(.title3.bold()).padding(.horizontal, 80)
                        }
                        LazyVGrid(columns: columns, spacing: 50) {
                            ForEach(videos) { video in
                                Button { playing = video } label: { VideoCard(claim: video) }
                                    .buttonStyle(LiftButtonStyle())
                            }
                        }
                        .padding(.horizontal, 80)
                    }
                }
            }
            .overlay {
                if let error {
                    ProblemView(error: error) { attempt += 1 }
                } else if nothingFound {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Videos and channels")
            .task(id: "\(attempt)|\(query)") { await search() }
            .navigationDestination(for: Claim.self) { ChannelView(channel: $0) }
        }
        .fullScreenCover(item: $playing) { PlayerView(claim: $0) }
    }

    private func search() async {
        nothingFound = false
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            channels = []
            videos = []
            error = nil
            return
        }
        // Debounce: typing on the Siri Remote is slow, so wait for a pause before hitting the network.
        try? await Task.sleep(for: .milliseconds(400))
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
