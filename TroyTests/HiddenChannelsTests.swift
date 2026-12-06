import Foundation
import Testing
@testable import Troy

struct HiddenChannelsTests {
    private func video(channel: String?) throws -> Claim {
        let uploader = channel.map { #","signing_channel":{"claim_id":"\#($0)","name":"@c"}"# } ?? ""
        let json = #"{"claim_id":"v","name":"v","permanent_url":"lbry://v#v"\#(uploader)}"#
        return try OdyseeAPI.decoder.decode(Claim.self, from: Data(json.utf8))
    }

    private func freshDefaults() -> UserDefaults {
        let name = "HiddenChannelsTests-\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func hidingFiltersAndPersists() throws {
        let defaults = freshDefaults()
        let hidden = HiddenChannels(defaults: defaults)
        let summary = try #require(try video(channel: "abc").signingChannel).summary
        hidden.hide(summary)
        #expect(!hidden.allows(try video(channel: "abc")))
        #expect(hidden.allows(try video(channel: "other")))
        #expect(hidden.allows(try video(channel: nil)))
        #expect(HiddenChannels(defaults: defaults).contains("abc"))
        hidden.showAll()
        #expect(!HiddenChannels(defaults: defaults).contains("abc"))
    }

    @Test func reportLinkMatchesOdysee() throws {
        #expect(ReportView.reportURL(for: try video(channel: nil))?.absoluteString == "https://odysee.com/$/report_content?claimId=v")
    }
}

private extension Claim.Channel {
    var summary: ChannelSummary { ChannelSummary(self) }
}
