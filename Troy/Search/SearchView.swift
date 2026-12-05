import SwiftUI

struct SearchView: View {
    @State private var query = ""
    @State private var results: [Claim] = []
    @State private var error: Error?
    @State private var playing: Claim?
    @State private var attempt = 0
    @State private var searchedText: String?

    private let columns = [GridItem(.adaptive(minimum: VideoCard.width), spacing: 40)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 50) {
                    ForEach(results) { video in
                        Button { playing = video } label: { VideoCard(claim: video) }
                            .buttonStyle(LiftButtonStyle())
                    }
                }
                .padding(.horizontal, 80)
            }
            .overlay {
                if let error {
                    ProblemView(error: error) { attempt += 1 }
                } else if results.isEmpty, let searchedText, searchedText == query.trimmingCharacters(in: .whitespacesAndNewlines) {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Videos")
            .task(id: "\(attempt)|\(query)") { await search() }
        }
        .fullScreenCover(item: $playing) { PlayerView(claim: $0) }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            results = []
            searchedText = nil
            error = nil
            return
        }
        // Debounce: typing on the Siri Remote is slow, so wait for a pause before hitting the network.
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        do {
            results = try await OdyseeAPI().search(text)
            searchedText = text
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error
        }
    }
}
