import SwiftUI
import UIKit

/// A thumbnail that retries. AsyncImage gives up after one failure (a dropped connection, or a row moving while
/// it loads), which left whole rows blank on a real Apple TV.
struct Thumbnail: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
                }
            }
            .clipped()
            // Cancelled when scrolled away and restarted on return, so a failed image gets another chance.
            .task(id: url) { image = await Self.load(url) }
    }

    private static let cache = NSCache<NSURL, UIImage>()

    private static func load(_ url: URL?) async -> UIImage? {
        guard let url else { return nil }
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        for attempt in 0..<3 {
            if attempt > 0 { try? await Task.sleep(for: .seconds(attempt)) }
            guard !Task.isCancelled else { return nil }
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = await UIImage(data: data)?.byPreparingForDisplay()
            else { continue }
            cache.setObject(image, forKey: url as NSURL)
            return image
        }
        return nil
    }
}
