import CoreImage.CIFilterBuiltins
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
                SourceCode()
            }
            .frame(maxWidth: 1200, alignment: .leading)
            .padding(80)
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        AboutSection(title: title, text: text)
    }

    /// Apple TV has no browser, so the repository is a QR code to scan with a phone, with the address beside it.
    private struct SourceCode: View {
        static let address = "github.com/scotCW/Project-Troy"
        @FocusState private var focused: Bool

        var body: some View {
            HStack(alignment: .center, spacing: 40) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Source Code").font(.title3.bold())
                    Text("Troy is open source and in the public domain. Scan the code with your phone, or visit \(Self.address).").font(.body)
                }
                if let code = Self.qrCode {
                    Image(decorative: code, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 220, height: 220)
                        .padding(16)
                        .background(.white, in: .rect(cornerRadius: 12))
                }
            }
            .padding(24)
            .background(Color.primary.opacity(focused ? 0.12 : 0), in: .rect(cornerRadius: 16))
            .focusable()
            .focused($focused)
            .accessibilityElement(children: .combine)
        }

        private static let qrCode: CGImage? = {
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data("https://\(address)".utf8)
            guard let image = filter.outputImage else { return nil }
            return CIContext().createCGImage(image, from: image.extent)
        }()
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
