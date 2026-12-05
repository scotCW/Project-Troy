import SwiftUI

/// A channel's videos, newest first, loading more as the viewer scrolls down.
struct ChannelView: View {
    let channel: Claim
    @State private var videos: [Claim] = []
    @State private var pagesLoaded = 0
    @State private var hasMore = true
    @State private var error: Error?
    @State private var playing: Claim?

    private static let pageSize = 24
    private let columns = [GridItem(.adaptive(minimum: VideoCard.width), spacing: 40)]

    var body: some View {
        ScrollView {
            // Lazy, so the loading spinner at the end only appears (and fetches) once scrolled to.
            LazyVStack(alignment: .leading, spacing: 50) {
                HStack(spacing: 30) {
                    ChannelAvatar(channel: channel, size: 140)
                    Text(channel.title).font(.title2.bold())
                }
                LazyVGrid(columns: columns, spacing: 50) {
                    ForEach(videos) { video in
                        Button { playing = video } label: { VideoCard(claim: video) }
                            .buttonStyle(LiftButtonStyle())
                    }
                }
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
            let next = try await OdyseeAPI().videos(inChannel: channel.claimId, page: pagesLoaded + 1, pageSize: Self.pageSize)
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
    let channel: Claim

    var body: some View {
        VStack(spacing: 16) {
            ChannelAvatar(channel: channel, size: 200)
            Text(channel.title)
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
        }
        .frame(width: 240)
    }
}

struct ChannelAvatar: View {
    let channel: Claim
    let size: CGFloat

    var body: some View {
        Thumbnail(url: channel.thumbnailURL(width: 400, height: 400))
            .frame(width: size, height: size)
            .clipShape(.circle)
    }
}
