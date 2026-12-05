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
        #expect(claim.thumbnailURL?.absoluteString == "https://thumbnails.odycdn.com/optimize/s:800:450/quality:85/plain/https://thumbs.odycdn.com/x.webp")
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

    @Test func alreadyOptimizedIsKept() throws {
        let url = "https://thumbnails.odycdn.com/optimize/s:390:220/quality:85/plain/https://spee.ch/a.png"
        #expect(try claim(thumbnail: url).thumbnailURL?.absoluteString == url)
    }

    @Test func channelAvatarIsSquare() throws {
        let url = try claim(thumbnail: "https://thumbnails.lbry.com/UCx").thumbnailURL(width: 400, height: 400)
        #expect(url?.absoluteString == "https://thumbnails.odycdn.com/optimize/s:400:400/quality:85/plain/https://thumbnails.lbry.com/UCx")
    }

    @Test func nonWebSchemeIsDropped() throws {
        #expect(try claim(thumbnail: "file:///etc/hosts").thumbnailURL == nil)
    }
}
