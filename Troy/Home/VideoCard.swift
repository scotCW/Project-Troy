import SwiftUI

struct VideoCard: View {
    let claim: Claim
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(WatchHistory.self) private var history

    static let width: CGFloat = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Thumbnail(url: claim.thumbnailURL)
            .frame(width: Self.width, height: Self.width * 9 / 16)
            .accessibilityHidden(true)
            .overlay(alignment: .topTrailing) {
                if entry?.watched == true {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.black, .white)
                        .padding(10)
                }
            }
            .overlay(alignment: .bottom) {
                if let entry, entry.position > 0 {
                    ProgressBar(progress: entry.progress).padding(.horizontal, 10).padding(.bottom, 4)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if let duration = claim.duration {
                    Text(duration, format: .time(pattern: duration >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
                        .font(.caption2.monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.7), in: .rect(cornerRadius: 6))
                        .foregroundStyle(.white)
                        .padding(10)
                        .padding(.bottom, entry.map { $0.position > 0 } == true ? 10 : 0)
                }
            }

            Text(claim.title)
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
            Text(byline)
                .font(.caption)
                .foregroundStyle(contrast == .increased ? .primary : .secondary)
                .lineLimit(1)
        }
        .frame(width: Self.width)
        // One spoken description per card instead of four fragments and a bare "14:16".
        // The date cluttered it, so VoiceOver offers it only under "More Content".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenDescription)
        .accessibilityCustomContent(AccessibilityCustomContentKey("Released"), age.map { Text($0) })
    }

    private var entry: WatchHistory.Entry? { history.entry(for: claim.claimId) }

    private var spokenDescription: String {
        let length = claim.duration.map { $0.formatted(.units(allowed: [.hours, .minutes], width: .wide)) }
        return [claim.title, claim.signingChannel?.title, length, progress].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ")
    }

    /// "12 minutes left", or "watched".
    private var progress: String? {
        guard let entry else { return nil }
        if entry.position > 0 {
            let left = Duration.seconds(max(Int(entry.remaining), 60)).formatted(.units(allowed: [.hours, .minutes], width: .wide))
            return "\(left) left"
        }
        return entry.watched ? "watched" : nil
    }

    private var age: String? {
        claim.releaseDate.map { $0.formatted(.relative(presentation: .named)) }
    }

    /// "Channel · 3 days ago"
    private var byline: String {
        [claim.signingChannel?.title, age].compactMap(\.self).joined(separator: " · ")
    }
}

/// A video that opens its detail screen when selected. Holding select offers "Go to Channel" (where `showsChannelLink`),
/// "Report Video" and "Hide Channel"; App Store guideline 1.2 requires the last two for user uploads.
struct VideoButton: View {
    let video: Claim
    var showsChannelLink = true
    /// For Continue Watching: takes the video off that row.
    var remove: ((Claim) -> Void)?
    @Environment(HiddenChannels.self) private var hidden
    @Environment(\.navigate) private var navigate
    @State private var reporting = false

    var body: some View {
        Button { navigate?(.video(video)) } label: { VideoCard(claim: video) }
            .buttonStyle(LiftButtonStyle())
            .contextMenu {
                if showsChannelLink, let channel = video.signingChannel {
                    Button("Go to \(channel.title)", systemImage: "person.crop.circle") {
                        navigate?(.channel(ChannelSummary(channel)))
                    }
                }
                if let remove {
                    Button("Remove from Continue Watching", systemImage: "minus.circle") { remove(video) }
                }
                Button("Report Video", systemImage: "flag") { reporting = true }
                if let channel = video.signingChannel {
                    Button("Hide \(channel.title)", systemImage: "eye.slash") {
                        hidden.hide(ChannelSummary(channel))
                    }
                }
            }
            .fullScreenCover(isPresented: $reporting) { ReportView(video: video) }
    }
}

/// Four cards across, lined up with the row titles. An adaptive grid centred itself and left a ragged left edge.
struct VideoGrid: View {
    let videos: [Claim]
    var showsChannelLink = true
    @Environment(HiddenChannels.self) private var hidden

    static let columns = Array(repeating: GridItem(.fixed(VideoCard.width), spacing: 40, alignment: .top), count: 4)

    var body: some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 50) {
            ForEach(videos.filter(hidden.allows)) { VideoButton(video: $0, showsChannelLink: showsChannelLink) }
        }
    }
}

/// Lifts the focused card. `.borderless` only highlights a plain `Image`, so a loaded thumbnail would show no focus at all.
struct LiftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Lifted(configuration: configuration)
    }

    private struct Lifted: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            if reduceMotion {
                // No zoom: a still outline marks the focused card instead.
                configuration.label
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(.white, lineWidth: isFocused ? 6 : 0)
                            .padding(-12)
                    }
                    .opacity(configuration.isPressed ? 0.7 : 1)
            } else {
                configuration.label
                    .scaleEffect(configuration.isPressed ? 1.02 : isFocused ? 1.08 : 1)
                    .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: 20, y: 12)
                    .animation(.easeOut(duration: 0.15), value: isFocused)
                    .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            }
        }
    }
}
