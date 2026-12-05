import AVKit
import SwiftUI

struct PlayerView: View {
    let claim: Claim
    @State private var player: AVPlayer?
    @State private var error: Error?
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let error {
                VStack(spacing: 40) {
                    ProblemView(error: error) { attempt += 1 }
                    Button("Back") { dismiss() }
                }
            } else if let player {
                PlayerController(player: player, claim: claim)
                    .ignoresSafeArea()
            } else {
                ProgressView()
            }
        }
        .task(id: attempt) { await load() }
        .onDisappear { player?.pause() }
    }

    private func load() async {
        error = nil
        player = nil
        do {
            let url = try await OdyseeAPI().streamingURL(for: claim)
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            player.play()
            self.player = player
            // A refused stream (e.g. HTTP 401 from Odysee's CDN) only shows up as the item failing; without this the screen stays black.
            if await item.settledStatus() == .failed {
                player.pause()
                self.player = nil
                // AVFoundation sometimes wraps the URL error; anything that isn't one counts as a refusal.
                let underlying = (item.error as NSError?)?.underlyingErrors.first
                let urlError = (item.error as? URLError) ?? (underlying as? URLError)
                self.error = urlError.map { $0 as Error } ?? PlaybackRefused()
            }
        } catch is CancellationError {
        } catch {
            self.error = error
        }
    }
}

/// AVPlayerViewController rather than SwiftUI's VideoPlayer: on tvOS it gives the full system transport bar, info panel and Siri Remote gestures.
private struct PlayerController: UIViewControllerRepresentable {
    let player: AVPlayer
    let claim: Claim

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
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
