import ImageIO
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

    /// Memory only, so it never outlives the app; Erase All Data empties it anyway.
    static func clearCache() { cache.removeAllObjects() }

    private static func load(_ url: URL?) async -> UIImage? {
        guard let url else { return nil }
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        for attempt in 0..<3 {
            if attempt > 0 { try? await Task.sleep(for: .seconds(attempt)) }
            guard !Task.isCancelled else { return nil }
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200
            else { continue }
            // A bad image won't get better on retry.
            guard let image = await decodeInBackground(data) else { return nil }
            cache.setObject(image, forKey: url as NSURL)
            return image
        }
        return nil
    }

    nonisolated static let maxBytes = 5_000_000
    nonisolated static let maxSourcePixels = 40_000_000
    nonisolated static let maxPixelSize = 1_280

    @concurrent nonisolated private static func decodeInBackground(_ data: Data) async -> UIImage? { decode(data) }

    /// Decodes at most `maxPixelSize` on the long side. Odysee's optimizer normally shrinks thumbnails already;
    /// this keeps one oversized or hostile image from using enough memory for tvOS to close the app.
    nonisolated static func decode(_ data: Data) -> UIImage? {
        guard data.count <= maxBytes,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width * height <= maxSourcePixels,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceShouldCacheImmediately: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
              ] as CFDictionary)
        else { return nil }
        return UIImage(cgImage: image)
    }
}
