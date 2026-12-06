import SwiftUI

/// A channel's videos, newest first, loading more as the viewer scrolls down.
struct ChannelView: View {
    let channel: ChannelSummary
    @State private var videos: [Claim] = []
    @State private var pagesLoaded = 0
    @State private var hasMore = true
    @State private var error: Error?
    @State private var playing: Claim?
    @Environment(HiddenChannels.self) private var hidden

    private static let pageSize = 24

    var body: some View {
        if hidden.contains(channel.id) {
            ContentUnavailableView {
                Label("Channel Hidden", systemImage: "eye.slash")
            } description: {
                Text("You hid \(channel.title). Its videos won't appear in Troy.")
            } actions: {
                Button("Show This Channel Again") { hidden.show(channel.id) }
            }
        } else {
            videoList
        }
    }

    private var videoList: some View {
        ScrollView {
            // Lazy, so the loading spinner at the end only appears (and fetches) once scrolled to.
            LazyVStack(alignment: .leading, spacing: 50) {
                HStack(spacing: 30) {
                    ChannelAvatar(url: channel.avatarURL, size: 140)
                    Text(channel.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                }
                VideoGrid(videos: videos, playing: $playing)
                if let error {
                    ProblemView(error: error) { self.error = nil }
                } else if hasMore {
                    // Loads the next page whenever this comes into view, and again after each page while it stays in view.
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .task(id: pagesLoaded) { await loadMore() }
                } else if videos.isEmpty {
                    ContentUnavailableView("No videos", systemImage: "play.rectangle", description: Text("This channel has no videos Troy can show."))
                }
            }
            .padding(.horizontal, 80)
            .padding(.vertical, 40)
        }
        .fullScreenCover(item: $playing) { PlayerView(claim: $0) }
    }

    private func loadMore() async {
        do {
            let next = try await OdyseeAPI().videos(inChannel: channel.id, page: pagesLoaded + 1, pageSize: Self.pageSize)
            // A new upload shifts the pages by one, so skip anything already shown.
            let known = Set(videos.map(\.id))
            videos += next.filter { !known.contains($0.id) }
            hasMore = next.count == Self.pageSize
            pagesLoaded += 1
        } catch where Task.isCancelled {
            // URLSession reports cancellation as URLError.cancelled, not CancellationError.
        } catch {
            self.error = error
        }
    }
}

struct ChannelCard: View {
    let channel: ChannelSummary

    var body: some View {
        VStack(spacing: 16) {
            ChannelAvatar(url: channel.avatarURL, size: 200)
            Text(channel.title)
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
        }
        .frame(width: 240)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(channel.title), channel")
    }
}

struct ChannelAvatar: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        Thumbnail(url: url)
            .frame(width: size, height: size)
            .clipShape(.circle)
            .accessibilityHidden(true)
    }
}

extension Binding where Value == ChannelSummary? {
    /// Opening a channel pushes it onto a navigation path; reading always gives nil.
    static func pushing(onto path: Binding<[ChannelSummary]>) -> Binding<ChannelSummary?> {
        Binding(get: { nil }, set: { if let channel = $0 { path.wrappedValue.append(channel) } })
    }
}
