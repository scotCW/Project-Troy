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
        Self.optimized(value?.thumbnail?.url, width: width, height: height)
    }

    static let thumbnailOptimizer = "https://thumbnails.odycdn.com/optimize/"

    /// Routes a thumbnail through Odysee's optimizer; nil unless it is a web URL.
    static func optimized(_ original: String?, width: Int, height: Int) -> URL? {
        guard let original, let scheme = URL(string: original)?.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else { return nil }
        if original.hasPrefix(thumbnailOptimizer) { return URL(string: original) }
        return URL(string: "\(thumbnailOptimizer)s:\(width):\(height)/quality:85/plain/\(original)")
    }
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
        let thumbnail: Thumbnail?
    }

    enum CodingKeys: String, CodingKey {
        case claimId, name, value, signingChannel
        case permanentURL = "permanentUrl"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        claimId = try container.decode(String.self, forKey: .claimId)
        name = try container.decode(String.self, forKey: .name)
        permanentURL = try container.decode(String.self, forKey: .permanentURL)
        value = try container.decodeIfPresent(Value.self, forKey: .value)
        // Odysee sometimes sends a partial uploader record (no claim_id); that shouldn't sink the whole result list.
        signingChannel = try? container.decodeIfPresent(Channel.self, forKey: .signingChannel)
    }
}

/// What a channel page needs, whether the channel came from search or from a video's uploader.
struct ChannelSummary: Hashable {
    let id: String
    let title: String
    let avatarURL: URL?

    init(_ channel: Claim) {
        id = channel.claimId
        title = channel.title
        avatarURL = channel.thumbnailURL(width: 400, height: 400)
    }

    init(_ channel: Claim.Channel) {
        id = channel.claimId
        title = channel.title
        avatarURL = Claim.optimized(channel.value?.thumbnail?.url, width: 400, height: 400)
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
