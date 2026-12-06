import AVKit
import SwiftUI

struct PlayerView: View {
    let claim: Claim
    @State private var player: AVPlayer?
    @State private var error: Error?
    @State private var attempt = 0
    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(HiddenChannels.self) private var hidden
    @State private var reporting = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let error {
                VStack(spacing: 40) {
                    ProblemView(error: error) { attempt += 1 }
                    Button("Back") { dismiss() }
                }
            } else {
                if let player {
                    PlayerController(player: player, claim: claim, menu: menu)
                        .ignoresSafeArea()
                }
                // Covers the player's black buffering screen until the first frames are ready.
                if !ready {
                    Loading(claim: claim)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
        }
        .task(id: attempt) { await load() }
        .onDisappear { player?.pause() }
        .fullScreenCover(isPresented: $reporting) { ReportView(video: claim) }
        .onChange(of: hidden.titles) {
            // Hiding the channel from the report screen also leaves its video.
            if let channel = claim.signingChannel, hidden.contains(channel.claimId) { dismiss() }
        }
    }

    /// Report and Hide in the transport bar, where App Review (guideline 1.2) and viewers can see them,
    /// not only in the long-press menu on a card.
    private var menu: UIMenu {
        var actions = [UIAction(title: "Report Video", image: UIImage(systemName: "flag")) { _ in
            player?.pause()
            reporting = true
        }]
        if let channel = claim.signingChannel {
            actions.append(UIAction(title: "Hide \(channel.title)", image: UIImage(systemName: "eye.slash")) { _ in
                hidden.hide(ChannelSummary(channel))
            })
        }
        return UIMenu(title: "More", image: UIImage(systemName: "ellipsis.circle"), children: actions)
    }

    private func load() async {
        error = nil
        player = nil
        ready = false
        do {
            let url = try await OdyseeAPI().streamingURL(for: claim)
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            player.play()
            self.player = player
            // A refused stream (e.g. HTTP 401 from Odysee's CDN) only shows up as the item failing; without this the screen stays black.
            let status = await item.settledStatus()
            withAnimation(reduceMotion ? nil : .default) { ready = status == .readyToPlay }
            if status == .failed {
                player.pause()
                self.player = nil
                // AVFoundation sometimes wraps the URL error; anything that isn't one counts as a refusal.
                let underlying = (item.error as NSError?)?.underlyingErrors.first
                let urlError = (item.error as? URLError) ?? (underlying as? URLError)
                self.error = urlError.map { $0 as Error } ?? PlaybackRefused()
            }
        } catch where Task.isCancelled {
            // URLSession reports cancellation as URLError.cancelled, not CancellationError.
        } catch {
            self.error = error
        }
    }
}

/// The video's thumbnail and title while the stream starts, instead of a bare spinner on black.
private struct Loading: View {
    let claim: Claim

    var body: some View {
        ZStack {
            Thumbnail(url: claim.thumbnailURL)
                .ignoresSafeArea()
                .overlay(.black.opacity(0.6))
            VStack(spacing: 30) {
                Text(claim.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                if let channel = claim.signingChannel {
                    Text(channel.title).foregroundStyle(.secondary)
                }
                ProgressView()
            }
            .padding(.horizontal, 200)
        }
    }
}

/// AVPlayerViewController rather than SwiftUI's VideoPlayer: on tvOS it gives the full system transport bar, info panel and Siri Remote gestures.
private struct PlayerController: UIViewControllerRepresentable {
    let player: AVPlayer
    let claim: Claim
    let menu: UIMenu

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.transportBarCustomMenuItems = [menu]
        player.currentItem?.externalMetadata = metadata
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    private var metadata: [AVMetadataItem] {
        var items = [item(.commonIdentifierTitle, claim.title)]
        if let channel = claim.signingChannel { items.append(item(.iTunesMetadataTrackSubTitle, channel.title)) }
        if let description = claim.value?.description { items.append(item(.commonIdentifierDescription, description)) }
        return items
    }

    private func item(_ identifier: AVMetadataIdentifier, _ value: String) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.value = value as NSString
        item.extendedLanguageTag = "und"
        return item
    }
}

extension AVPlayerItem {
    /// Waits until the item is ready or has failed (or the task is cancelled).
    /// Classic KVO: Combine's `publisher(for: \.status).values` never delivered the failure when tested on tvOS 26.2.
    func settledStatus() async -> Status {
        let (statuses, continuation) = AsyncStream.makeStream(of: Status.self)
        let observation = observe(\.status, options: [.initial, .new]) { item, _ in continuation.yield(item.status) }
        defer { observation.invalidate() }
        for await status in statuses where status != .unknown {
            return status
        }
        return status
    }
}
