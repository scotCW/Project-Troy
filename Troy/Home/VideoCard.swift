import SwiftUI

struct VideoCard: View {
    let claim: Claim
    @Environment(\.colorSchemeContrast) private var contrast

    static let width: CGFloat = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Thumbnail(url: claim.thumbnailURL)
            .frame(width: Self.width, height: Self.width * 9 / 16)
            .accessibilityHidden(true)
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

    private var spokenDescription: String {
        let length = claim.duration.map { $0.formatted(.units(allowed: [.hours, .minutes], width: .wide)) }
        return [claim.title, claim.signingChannel?.title, length].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ")
    }

    private var age: String? {
        claim.releaseDate.map { $0.formatted(.relative(presentation: .named)) }
    }

    /// "Channel · 3 days ago"
    private var byline: String {
        [claim.signingChannel?.title, age].compactMap(\.self).joined(separator: " · ")
    }
}

/// A video that plays when selected. Holding select offers "Go to Channel" (where `openChannel` is given),
/// "Report Video" and "Hide Channel"; App Store guideline 1.2 requires the last two for user uploads.
struct VideoButton: View {
    let video: Claim
    @Binding var playing: Claim?
    var openChannel: Binding<ChannelSummary?>?
    @Environment(HiddenChannels.self) private var hidden
    @State private var reporting = false

    var body: some View {
        Button { playing = video } label: { VideoCard(claim: video) }
            .buttonStyle(LiftButtonStyle())
            .contextMenu {
                if let openChannel, let channel = video.signingChannel {
                    Button("Go to \(channel.title)", systemImage: "person.crop.circle") {
                        openChannel.wrappedValue = ChannelSummary(channel)
                    }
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
    @Binding var playing: Claim?
    var openChannel: Binding<ChannelSummary?>?
    @Environment(HiddenChannels.self) private var hidden

    static let columns = Array(repeating: GridItem(.fixed(VideoCard.width), spacing: 40, alignment: .top), count: 4)

    var body: some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 50) {
            ForEach(videos.filter(hidden.allows)) { VideoButton(video: $0, playing: $playing, openChannel: openChannel) }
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
