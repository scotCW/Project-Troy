import SwiftUI

/// A video's details, with Play (or Resume and Start Over), Report and Hide.
struct VideoDetailView: View {
    let video: Claim
    @Environment(WatchHistory.self) private var history
    @Environment(HiddenChannels.self) private var hidden
    @Environment(\.navigate) private var navigate
    @Environment(\.dismiss) private var dismiss
    @State private var playback: Playback?
    @State private var reporting = false
    @State private var readingDescription = false
    @FocusState private var playFocused: Bool

    struct Playback: Identifiable {
        let id = UUID()
        let start: Double?
    }

    private var resumeAt: Double? { history.resumePosition(for: video.claimId) }
    private var entry: WatchHistory.Entry? { history.entry(for: video.claimId) }

    var body: some View {
        HStack(alignment: .top, spacing: 70) {
            Thumbnail(url: video.thumbnailURL)
                .frame(width: 800, height: 450)
                .overlay(alignment: .bottom) {
                    if let entry, entry.position > 0 { ProgressBar(progress: entry.progress).padding(16) }
                }
                .clipShape(.rect(cornerRadius: 20))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 28) {
                Text(video.title)
                    .font(.title2.bold())
                    .lineLimit(3)
                    .accessibilityAddTraits(.isHeader)
                if let channel = video.signingChannel {
                    Button { navigate?(.channel(ChannelSummary(channel))) } label: {
                        Label(channel.title, systemImage: "person.crop.circle").lineLimit(1)
                    }
                    .accessibilityLabel("Go to \(channel.title)")
                }
                if !details.isEmpty {
                    Text(details).foregroundStyle(.secondary)
                }

                HStack(spacing: 30) {
                    // One button that changes title, so focus stays on it when the player closes and Resume replaces Play.
                    Button(resumeAt.map { "Resume from \(Self.timestamp($0))" } ?? "Play", systemImage: "play.fill") {
                        playback = Playback(start: resumeAt)
                    }
                    .focused($playFocused)
                    if resumeAt != nil {
                        Button("Start Over", systemImage: "arrow.counterclockwise") { playback = Playback(start: nil) }
                    }
                }

                HStack(spacing: 30) {
                    Button("Report", systemImage: "flag") { reporting = true }
                        .accessibilityLabel("Report Video")
                    if let channel = video.signingChannel {
                        Button("Hide Channel", systemImage: "eye.slash") { hidden.hide(ChannelSummary(channel)) }
                            .accessibilityLabel("Hide \(channel.title)")
                    }
                }

                if let description {
                    // Long descriptions can't scroll here without focus, so the full text opens on its own screen.
                    Button { readingDescription = true } label: {
                        Text(description)
                            .font(.callout)
                            .lineLimit(4)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(24)
                    }
                    .buttonStyle(.card)
                    .accessibilityLabel("Description")
                    .accessibilityHint("Shows the full description")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .defaultFocus($playFocused, true)
        .fullScreenCover(item: $playback, onDismiss: { playFocused = true }) { PlayerView(claim: video, startAt: $0.start) }
        .fullScreenCover(isPresented: $reporting) { ReportView(video: video) }
        .sheet(isPresented: $readingDescription) { FullDescription(title: video.title, text: description ?? "") }
        .onChange(of: hidden.titles) {
            // Hiding the channel, here or from the player or report screen, leaves its video.
            if !hidden.allows(video) { dismiss() }
        }
    }

    private var description: String? {
        guard let text = video.value?.description?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// "12 minutes · 3 days ago"
    private var details: String {
        [
            video.duration.map { $0.formatted(.units(allowed: [.hours, .minutes], width: .wide)) },
            video.releaseDate.map { $0.formatted(.relative(presentation: .named)) },
            entry?.watched == true ? "Watched" : nil,
        ].compactMap(\.self).joined(separator: " · ")
    }

    static func timestamp(_ seconds: Double) -> String {
        let duration = Duration.seconds(Int(seconds))
        return duration.formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

private struct FullDescription: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                Text(title).font(.title3.bold())
                Text(text).font(.body)
            }
            .frame(maxWidth: 1400, alignment: .leading)
            .padding(80)
            // Focusable, so the remote can scroll a long description.
            .focusable()
        }
    }
}

/// How far into a video the viewer got.
struct ProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(.black.opacity(0.6))
                .overlay(alignment: .leading) {
                    Capsule().fill(.white).frame(width: max(proxy.size.width * progress, 8))
                }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
