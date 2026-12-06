import SwiftUI

/// Reports go to Odysee, which moderates the content; Troy only opens Odysee's own report form on the viewer's phone.
struct ReportView: View {
    let video: Claim
    @Environment(HiddenChannels.self) private var hidden
    @Environment(\.dismiss) private var dismiss

    /// The page odysee.com's own "Report content" action opens.
    static func reportURL(for video: Claim) -> URL? {
        var components = URLComponents(string: "https://odysee.com/$/report_content")
        components?.queryItems = [URLQueryItem(name: "claimId", value: video.claimId)]
        return components?.url
    }

    var body: some View {
        HStack(alignment: .center, spacing: 80) {
            VStack(alignment: .leading, spacing: 30) {
                Text("Report Video").font(.title2.bold())
                Text(video.title).font(.headline).lineLimit(2)
                Text("Scan the code with your phone to report this video to Odysee, which reviews reports. Odysee may ask you to sign in.")
                    .font(.body)
                HStack(spacing: 30) {
                    if let channel = video.signingChannel {
                        Button("Hide \(channel.title)", systemImage: "eye.slash") {
                            hidden.hide(ChannelSummary(channel))
                            dismiss()
                        }
                    }
                    Button("Done") { dismiss() }
                }
                .padding(.top, 20)
            }
            .frame(maxWidth: 900, alignment: .leading)
            if let url = Self.reportURL(for: video) {
                QRCode(url: url, size: 360)
                    .accessibilityLabel("QR code for Odysee's report page")
            }
        }
        .padding(80)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A full-screen cover is see-through on tvOS; without this the text sat on top of the paused video.
        .background(.background)
    }
}
