import SwiftUI

/// The "unofficial" notice and privacy summary. The App Store requires both to be findable in the app.
struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 50) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Troy").font(.largeTitle.bold())
                    Text(version).foregroundStyle(.secondary)
                }
                section("Unofficial", "Troy is an independent app for watching videos on Odysee. It is not made, endorsed or supported by Odysee.")
                section("Privacy", "Troy collects nothing: no accounts of its own, no analytics, no ads, no tracking. To show and play videos it connects only to Odysee's servers, which see your IP address and what you watch, as covered by Odysee's privacy policy.")
                section("Content", "Videos are uploaded by Odysee's users. Troy hides videos marked mature and Shorts. Some creators' videos only play on odysee.com; Troy shows them as unavailable.")
                Moderation()
                SourceCode()
            }
            .frame(maxWidth: 1200, alignment: .leading)
            .padding(80)
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        AboutSection(title: title, text: text)
    }

    /// The repository doubles as the contact point (App Store guideline 1.2 asks for published contact details).
    private struct SourceCode: View {
        static let address = "github.com/scotCW/Project-Troy"
        @FocusState private var focused: Bool

        var body: some View {
            HStack(alignment: .center, spacing: 40) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Source Code and Contact").font(.title3.bold())
                    Text("Troy is open source and in the public domain. To report a problem or get in touch, open an issue at \(Self.address)/issues, or scan the code with your phone.").font(.body)
                }
                QRCode(url: URL(string: "https://\(Self.address)")!)
            }
            .padding(24)
            .background(Color.primary.opacity(focused ? 0.12 : 0), in: .rect(cornerRadius: 16))
            .focusable()
            .focused($focused)
            .accessibilityElement(children: .combine)
        }
    }

    /// How to report and hide, and the way back for hidden channels.
    private struct Moderation: View {
        @Environment(HiddenChannels.self) private var hidden

        var body: some View {
            VStack(alignment: .leading, spacing: 20) {
                AboutSection(title: "Reporting and Hiding", text: "To report a video to Odysee or hide its channel, hold select on the video, or choose More (…) while it plays. Hidden channels are kept on this Apple TV only.")
                if !hidden.titles.isEmpty {
                    let count = hidden.titles.count
                    Button(count == 1 ? "Show 1 Hidden Channel Again" : "Show \(count) Hidden Channels Again") { hidden.showAll() }
                        .padding(.horizontal, 24)
                }
            }
        }
    }

    /// Each section takes focus, so the remote can scroll the page and VoiceOver reads it a section at a time.
    private struct AboutSection: View {
        let title: String
        let text: String
        @FocusState private var focused: Bool

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.title3.bold())
                Text(text).font(.body)
            }
            .padding(24)
            .background(Color.primary.opacity(focused ? 0.12 : 0), in: .rect(cornerRadius: 16))
            .focusable()
            .focused($focused)
            .accessibilityElement(children: .combine)
        }
    }
}
