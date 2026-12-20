import Foundation
import Testing
@testable import Troy

/// Everything Troy keeps between launches has to be changeable in Settings, and Erase All Data must leave
/// nothing behind that a fresh install wouldn't have.
@MainActor
struct StoredDataTests {
    private let suite = "StoredDataTests-\(UUID().uuidString)"
    private var defaults: UserDefaults { UserDefaults(suiteName: suite)! }

    private func video(_ id: String) -> Claim {
        Claim(claimId: id, name: "n-\(id)", permanentURL: "lbry://n#\(id)",
              value: .init(title: "Video \(id)", description: nil, thumbnail: nil, video: .init(duration: 600), releaseTime: nil),
              signingChannel: nil)
    }

    private func category(_ name: String) -> HomeCategory {
        HomeCategory(name: name, label: name.capitalized, sortOrder: nil, channelIds: ["c"], channelLimit: nil, pageSize: nil, daysOfContent: nil)
    }

    @Test func recordingCanBeTurnedOffAndStaysOff() {
        let history = WatchHistory(defaults: defaults)
        #expect(history.isRecording)
        history.record(video("a"), position: 100, duration: 600)
        history.isRecording = false
        history.record(video("b"), position: 100, duration: 600)
        history.record(video("a"), position: 300, duration: 600)
        #expect(history.entries.map(\.id) == ["a"])
        #expect(history.resumePosition(for: "a") == 100)

        let reloaded = WatchHistory(defaults: defaults)
        #expect(!reloaded.isRecording)
        reloaded.isRecording = true
        #expect(WatchHistory(defaults: defaults).isRecording)
        #expect(defaults.object(forKey: "watchHistoryPaused") == nil)
    }

    @Test func eraseAllLeavesNothingStored() {
        let defaults = defaults
        let history = WatchHistory(defaults: defaults)
        let hidden = HiddenChannels(defaults: defaults)
        let layout = HomeLayout(defaults: defaults)
        let odysee = OdyseeStatus(defaults: defaults, isOnline: { true })
        odysee.observe(URLError(.cannotFindHost))
        layout.merge([category("featured"), category("tech")])
        layout.move("tech", .top)
        layout.set("featured", on: false)
        history.record(video("a"), position: 100, duration: 600)
        history.isRecording = false
        hidden.hide(ChannelSummary(video("ch")))

        history.eraseAll()
        hidden.eraseAll()
        layout.eraseAll()
        odysee.eraseAll()

        for key in WatchHistory.storedKeys + HiddenChannels.storedKeys + HomeLayout.storedKeys + OdyseeStatus.storedKeys {
            #expect(defaults.object(forKey: key) == nil, "\(key) is still stored")
        }
        #expect(history.entries.isEmpty && history.isRecording)
        #expect(hidden.titles.isEmpty)
        #expect(layout.rows.map(\.id) == ["troy.continueWatching", "featured", "tech"])
        #expect(layout.off.isEmpty)

        let reloaded = HomeLayout(defaults: defaults)
        #expect(reloaded.rows.map(\.id) == HomeLayout.ownRows.map(\.id))
        #expect(WatchHistory(defaults: defaults).isRecording)
    }
}
