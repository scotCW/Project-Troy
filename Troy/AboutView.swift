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
            }
            .frame(maxWidth: 1200, alignment: .leading)
            .padding(80)
            // Lets the focus engine scroll a screen that has nothing to select.
            .focusable()
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            Text(text).font(.body)
        }
    }
}
