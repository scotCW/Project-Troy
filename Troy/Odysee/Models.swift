import Foundation

/// A published item on Odysee: a video ("stream") or a channel. Only the fields Troy uses are decoded.
/// The same type serves both, since the fields Troy shows (title, thumbnail) are shared.
struct Claim: Decodable, Identifiable, Hashable {
    let claimId: String
    let name: String
    let permanentURL: String
    let value: Value?
    let signingChannel: Channel?

    var id: String { claimId }
    var title: String { value?.title ?? name }
    /// Uploaders can point thumbnails at any host. Loading them through Odysee's optimizer (as odysee.com does)
    /// keeps the viewer's IP away from those hosts and caps the image size.
    var thumbnailURL: URL? { thumbnailURL(width: 800, height: 450) }

    /// For a channel, this is its avatar.
    func thumbnailURL(width: Int, height: Int) -> URL? {
        guard let original = value?.thumbnail?.url, let scheme = URL(string: original)?.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else { return nil }
        if original.hasPrefix(Self.thumbnailOptimizer) { return URL(string: original) }
        return URL(string: "\(Self.thumbnailOptimizer)s:\(width):\(height)/quality:85/plain/\(original)")
    }

    static let thumbnailOptimizer = "https://thumbnails.odycdn.com/optimize/"
    var duration: Duration? { value?.video?.duration.map { .seconds($0) } }
    var releaseDate: Date? { value?.releaseTime.flatMap(Double.init).map { Date(timeIntervalSince1970: $0) } }

    struct Value: Decodable, Hashable {
        let title: String?
        let description: String?
        let thumbnail: Thumbnail?
        let video: Video?
        let releaseTime: String?
    }

    struct Thumbnail: Decodable, Hashable {
        let url: String?
    }

    struct Video: Decodable, Hashable {
        let duration: Int?
    }

    struct Channel: Decodable, Hashable {
        let claimId: String
        let name: String
        let value: ChannelValue?

        var title: String { value?.title ?? name }
    }

    struct ChannelValue: Decodable, Hashable {
        let title: String?
    }

    enum CodingKeys: String, CodingKey {
        case claimId, name, value, signingChannel
        case permanentURL = "permanentUrl"
    }
}

/// One row of Odysee's curated home page (e.g. "Tech", "Gaming"), as served by `/$/api/content/v2/get`.
struct HomeCategory: Decodable, Identifiable, Hashable {
    let name: String
    let label: String
    let sortOrder: Int?
    let channelIds: [String]?
    let channelLimit: String?
    let pageSize: Int?
    let daysOfContent: Int?

    var id: String { name }
}
