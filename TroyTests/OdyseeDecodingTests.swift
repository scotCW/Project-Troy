import Foundation
import Testing
@testable import Troy

// Fixtures are trimmed copies of real responses (fetched 2026-12-04), kept to the fields Troy reads.
struct OdyseeDecodingTests {
    @Test func decodesClaimSearchItem() throws {
        let json = """
        {"claim_id":"2709c6915d01d86ea53cbe33912b448f844a2dc8","name":"some-video",
         "permanent_url":"lbry://some-video#2709c6915d01d86ea53cbe33912b448f844a2dc8",
         "signing_channel":{"claim_id":"604ec1c751082e66a4e449ff42f5e2ed20febc18","name":"@chan","value":{"title":"A Channel"}},
         "value":{"title":"A Video","release_time":"1764806400","thumbnail":{"url":"https://thumbs.odycdn.com/x.webp"},
                  "video":{"duration":3725,"height":1080,"width":1920}}}
        """
        let claim = try OdyseeAPI.decoder.decode(Claim.self, from: Data(json.utf8))
        #expect(claim.title == "A Video")
        #expect(claim.signingChannel?.title == "A Channel")
        #expect(claim.duration == .seconds(3725))
        #expect(claim.releaseDate == Date(timeIntervalSince1970: 1_764_806_400))
        #expect(claim.thumbnailURL?.absoluteString == "https://thumbnails.odycdn.com/optimize/s:800:450/quality:85/plain/https%3A%2F%2Fthumbs.odycdn.com%2Fx.webp")
    }

    @Test func fallsBackToNameWithoutMetadata() throws {
        let json = #"{"claim_id":"abc","name":"bare-claim","permanent_url":"lbry://bare-claim#abc"}"#
        let claim = try OdyseeAPI.decoder.decode(Claim.self, from: Data(json.utf8))
        #expect(claim.title == "bare-claim")
        #expect(claim.duration == nil)
    }

    // Seen in search results on 2026-12-05: an uploader record without claim_id broke the whole list.
    @Test func partialUploaderIsDropped() throws {
        let json = #"{"claim_id":"abc","name":"v","permanent_url":"lbry://v#abc","signing_channel":{"name":"@chan"}}"#
        let claim = try OdyseeAPI.decoder.decode(Claim.self, from: Data(json.utf8))
        #expect(claim.signingChannel == nil)
    }

    @Test func decodesHomeCategory() throws {
        let json = """
        {"channelIds":["604ec1c751082e66a4e449ff42f5e2ed20febc18"],"name":"tech","sortOrder":80,"label":"Tech",
         "channelLimit":"2","exclude_shorts":true,"daysOfContent":180,"pageSize":12}
        """
        let category = try OdyseeAPI.decoder.decode(HomeCategory.self, from: Data(json.utf8))
        #expect(category.label == "Tech")
        #expect(category.channelLimit == "2")
        #expect(category.pageSize == 12)
    }
}

struct ThumbnailTests {
    private func claim(thumbnail: String) throws -> Claim {
        let json = #"{"claim_id":"a","name":"n","permanent_url":"lbry://n#a","value":{"thumbnail":{"url":"\#(thumbnail)"}}}"#
        return try OdyseeAPI.decoder.decode(Claim.self, from: Data(json.utf8))
    }

    @Test func thirdPartyHostGoesThroughOptimizer() throws {
        #expect(try claim(thumbnail: "https://i.ytimg.com/vi/x/hq.jpg").thumbnailURL?.host() == "thumbnails.odycdn.com")
    }

    // The uploader's own optimizer options are dropped, so they can't ask for a huge image (security review, 2026-12-06).
    @Test func alreadyOptimizedIsRewrapped() throws {
        let url = "https://thumbnails.odycdn.com/optimize/s:9000:9000/enlarge:1/plain/https://spee.ch/a.png"
        #expect(try claim(thumbnail: url).thumbnailURL?.absoluteString
                == "https://thumbnails.odycdn.com/optimize/s:800:450/quality:85/plain/https%3A%2F%2Fspee.ch%2Fa.png")
    }

    @Test func optimizerURLWithoutSourceIsDropped() throws {
        #expect(try claim(thumbnail: "https://thumbnails.odycdn.com/optimize/s:9000:9000/abc").thumbnailURL == nil)
    }

    // A `?` or `#` in the source used to end the optimizer's path early.
    @Test func sourceIsEscapedWhole() throws {
        let url = try claim(thumbnail: "https://e.com/x.png?size=big#frag").thumbnailURL
        #expect(url?.host() == "thumbnails.odycdn.com")
        #expect(url?.query == nil)
        #expect(url?.fragment == nil)
        #expect(url?.absoluteString.hasSuffix("/plain/https%3A%2F%2Fe.com%2Fx.png%3Fsize%3Dbig%23frag") == true)
    }

    @Test func channelAvatarIsSquare() throws {
        let url = try claim(thumbnail: "https://thumbnails.lbry.com/UCx").thumbnailURL(width: 400, height: 400)
        #expect(url?.absoluteString == "https://thumbnails.odycdn.com/optimize/s:400:400/quality:85/plain/https%3A%2F%2Fthumbnails.lbry.com%2FUCx")
    }

    @Test func nonWebSchemeIsDropped() throws {
        #expect(try claim(thumbnail: "file:///etc/hosts").thumbnailURL == nil)
    }
}

struct RequestTests {
    @Test func plusSurvivesInSearch() {
        let url = OdyseeAPI.lighthouseURL("c++ & more=1", size: 5, [])
        let query = url.query(percentEncoded: true) ?? ""
        #expect(query.contains("s=c%2B%2B%20%26%20more%3D1"))
        #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "c++ & more=1")
    }

    @Test func strangeDayCountsDontOverflow() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(OdyseeAPI.releasedSince(days: 180, now: now) == 1_800_000_000 - 180 * 86_400)
        #expect(OdyseeAPI.releasedSince(days: -5, now: now) == 1_800_000_000)
        #expect(OdyseeAPI.releasedSince(days: .max, now: now) == 1_800_000_000 - 36_500 * 86_400)
        #expect(OdyseeAPI.releasedSince(days: .min, now: now) == 1_800_000_000)
    }
}
