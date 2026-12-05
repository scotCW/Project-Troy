import SwiftUI

struct VideoCard: View {
    let claim: Claim

    static let width: CGFloat = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AsyncImage(url: claim.thumbnailURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: Self.width, height: Self.width * 9 / 16)
            .clipped()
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
            if let channel = claim.signingChannel {
                Text(channel.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: Self.width)
    }
}

/// Lifts the focused card. `.borderless` only highlights a plain `Image`, so an `AsyncImage` thumbnail would show no focus at all.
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
