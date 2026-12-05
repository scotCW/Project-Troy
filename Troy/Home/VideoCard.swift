import SwiftUI

struct VideoCard: View {
    let claim: Claim

    static let width: CGFloat = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Thumbnail(url: claim.thumbnailURL)
            .frame(width: Self.width, height: Self.width * 9 / 16)
            .overlay(alignment: .bottomTrailing) {
                if let duration = claim.duration {
                    Text(duration, format: .time(pattern: duration >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
                        .font(.caption2.monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.7), in: .rect(cornerRadius: 6))
                        .foregroundStyle(.white)
                        .padding(10)
                }
            }

            Text(claim.title)
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
            Text(byline)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: Self.width)
    }

    /// "Channel · 3 days ago"
    private var byline: String {
        let age = claim.releaseDate.map { $0.formatted(.relative(presentation: .named)) }
        return [claim.signingChannel?.title, age].compactMap(\.self).joined(separator: " · ")
    }
}

/// A video that plays when selected. Holding select offers "Go to Channel" where `openChannel` is given.
struct VideoButton: View {
    let video: Claim
    @Binding var playing: Claim?
    var openChannel: Binding<ChannelSummary?>?

    var body: some View {
        Button { playing = video } label: { VideoCard(claim: video) }
            .buttonStyle(LiftButtonStyle())
            .contextMenu {
                if let openChannel, let channel = video.signingChannel {
                    Button("Go to \(channel.title)", systemImage: "person.crop.circle") {
                        openChannel.wrappedValue = ChannelSummary(channel)
                    }
                }
            }
    }
}

/// Four cards across, lined up with the row titles. An adaptive grid centred itself and left a ragged left edge.
struct VideoGrid: View {
    let videos: [Claim]
    @Binding var playing: Claim?
    var openChannel: Binding<ChannelSummary?>?

    static let columns = Array(repeating: GridItem(.fixed(VideoCard.width), spacing: 40, alignment: .top), count: 4)

    var body: some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 50) {
            ForEach(videos) { VideoButton(video: $0, playing: $playing, openChannel: openChannel) }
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

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 1.02 : isFocused ? 1.08 : 1)
                .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: 20, y: 12)
                .animation(.easeOut(duration: 0.15), value: isFocused)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
        }
    }
}
