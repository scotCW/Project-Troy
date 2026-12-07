import Foundation
import Testing
@testable import Troy

@MainActor
struct WatchHistoryTests {
    private let defaults: UserDefaults
    private let suite = "WatchHistoryTests-\(UUID().uuidString)"

    init() {
        defaults = UserDefaults(suiteName: suite)!
    }

    private func video(_ id: String, duration: Int = 600, description: String? = "A long description") -> Claim {
        Claim(claimId: id, name: "n-\(id)", permanentURL: "lbry://n#\(id)",
              value: .init(title: "Video \(id)", description: description, thumbnail: nil, video: .init(duration: duration), releaseTime: nil),
              signingChannel: nil)
    }

    @Test func shortViewingIsNotRecorded() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 20, duration: 600)
        #expect(history.entries.isEmpty)
    }

    @Test func positionIsRememberedAndPersists() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 125, duration: 600)
        #expect(history.resumePosition(for: "a") == 125)
        #expect(history.continueWatching.map(\.id) == ["a"])

        let reloaded = WatchHistory(defaults: defaults)
        #expect(reloaded.resumePosition(for: "a") == 125)
        #expect(reloaded.entry(for: "a")?.video.title == "Video a")
        // The description isn't kept: UserDefaults is small on tvOS.
        #expect(reloaded.entry(for: "a")?.video.value?.description == nil)
        #expect(reloaded.entry(for: "a")?.video.permanentURL == "lbry://n#a")
    }

    @Test func endOfVideoCountsAsWatched() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 300, duration: 600)
        history.record(video("a"), position: 575, duration: 600)  // 25 s left of 10 minutes: within the last 30 s
        let entry = history.entry(for: "a")
        #expect(entry?.watched == true)
        #expect(history.resumePosition(for: "a") == nil)
        #expect(history.continueWatching.isEmpty)
    }

    @Test func finishThresholds() {
        #expect(WatchHistory.isFinished(position: 3_541, duration: 3_600))   // last minute of an hour
        #expect(!WatchHistory.isFinished(position: 3_500, duration: 3_600))
        #expect(WatchHistory.isFinished(position: 106, duration: 120))       // at least 15 s
        #expect(!WatchHistory.isFinished(position: 100, duration: 120))
    }

    @Test func startingOverKeepsTheOldPositionUntil30Seconds() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 400, duration: 600)
        history.record(video("a"), position: 10, duration: 600)
        #expect(history.resumePosition(for: "a") == 400)
        history.record(video("a"), position: 45, duration: 600)
        #expect(history.resumePosition(for: "a") == 45)
    }

    @Test func mostRecentFirstAndCapped() {
        let history = WatchHistory(defaults: defaults)
        for i in 0..<(WatchHistory.limit + 5) {
            history.record(video("v\(i)"), position: 60, duration: 600, now: Date(timeIntervalSince1970: Double(i)))
        }
        #expect(history.entries.count == WatchHistory.limit)
        #expect(history.entries.first?.id == "v\(WatchHistory.limit + 4)")
        #expect(history.entry(for: "v0") == nil)

        history.record(video("v10"), position: 90, duration: 600)
        #expect(history.entries.first?.id == "v10")
    }

    @Test func durationFallsBackToTheVideos() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a", duration: 600), position: 100, duration: .nan)
        #expect(history.entry(for: "a")?.duration == 600)
    }

    @Test func removingFromContinueWatching() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 100, duration: 600)
        history.record(video("b"), position: 590, duration: 600)  // watched
        history.record(video("b"), position: 100, duration: 600)  // watching again
        history.removeFromContinueWatching("a")
        history.removeFromContinueWatching("b")
        #expect(history.entry(for: "a") == nil)
        #expect(history.entry(for: "b")?.watched == true)
        #expect(history.continueWatching.isEmpty)
    }

    @Test func clearRemovesEverything() {
        let history = WatchHistory(defaults: defaults)
        history.record(video("a"), position: 100, duration: 600)
        history.clear()
        #expect(history.entries.isEmpty)
        #expect(defaults.data(forKey: "watchHistory") == nil)
        #expect(WatchHistory(defaults: defaults).entries.isEmpty)
    }

    @Test func historyStaysSmall() throws {
        let history = WatchHistory(defaults: defaults)
        for i in 0..<WatchHistory.limit {
            history.record(video(String(repeating: "f", count: 40) + "\(i)", description: String(repeating: "x", count: 5_000)), position: 60, duration: 600)
        }
        let size = try #require(defaults.data(forKey: "watchHistory")).count
        #expect(size < 200_000, "Full history is \(size) bytes")
    }
}
