import Foundation
import Observation

/// What the viewer has watched and where they stopped, kept on this Apple TV only.
/// tvOS gives apps no lasting file storage, so this lives in UserDefaults, which is small: the list is capped.
@Observable
final class WatchHistory {
    struct Entry: Codable, Identifiable, Hashable {
        var video: Claim
        /// Seconds; 0 when there's nothing to resume.
        var position: Double
        var duration: Double
        var watched: Bool
        var updated: Date

        var id: String { video.claimId }
        var progress: Double { duration > 0 ? min(max(position / duration, 0), 1) : 0 }
        var remaining: Double { max(duration - position, 0) }
    }

    /// Most recent first.
    private(set) var entries: [Entry]
    /// Off: nothing new is recorded or updated; what's already there stays until cleared.
    var isRecording: Bool {
        didSet { isRecording ? defaults.removeObject(forKey: Self.pausedKey) : defaults.set(true, forKey: Self.pausedKey) }
    }
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "watchHistory"
    private static let pausedKey = "watchHistoryPaused"
    /// Everything this type keeps in UserDefaults.
    static let storedKeys = [key, pausedKey]

    static let limit = 200
    /// Less than this watched isn't worth resuming (or recording).
    static let minimumPosition: Double = 30

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        entries = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
        isRecording = !defaults.bool(forKey: Self.pausedKey)
    }

    func entry(for videoID: String) -> Entry? { entries.first { $0.id == videoID } }

    func resumePosition(for videoID: String) -> Double? {
        entry(for: videoID).flatMap { $0.position > 0 ? $0.position : nil }
    }

    /// Started but not finished, most recent first.
    var continueWatching: [Entry] { entries.filter { $0.position > 0 } }

    /// The end of a video: its last 5%, but at least 15 seconds and at most a minute, so end screens count as watched.
    static func isFinished(position: Double, duration: Double) -> Bool {
        duration - position <= max(15, min(60, duration * 0.05))
    }

    func record(_ video: Claim, position: Double, duration: Double?, now: Date = .now) {
        guard isRecording else { return }
        let duration = duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? video.duration.map { Double($0.components.seconds) } ?? 0
        guard duration > 0, position.isFinite, position >= 0 else { return }
        let existing = entries.firstIndex { $0.id == video.claimId }
        var entry = existing.map { entries[$0] }
            ?? Entry(video: video.forHistory, position: 0, duration: duration, watched: false, updated: now)
        if Self.isFinished(position: position, duration: duration) {
            entry.watched = true
            entry.position = 0
        } else if position >= Self.minimumPosition {
            entry.position = position
        } else {
            // Just started (or started over and left): keep what was there.
            return
        }
        entry.video = video.forHistory
        entry.duration = duration
        entry.updated = now
        if let existing { entries.remove(at: existing) }
        entries.insert(entry, at: 0)
        if entries.count > Self.limit { entries.removeLast(entries.count - Self.limit) }
        save()
    }

    /// Takes a video off Continue Watching; it stays marked as watched if it was.
    func removeFromContinueWatching(_ videoID: String) {
        guard let index = entries.firstIndex(where: { $0.id == videoID }) else { return }
        if entries[index].watched {
            entries[index].position = 0
        } else {
            entries.remove(at: index)
        }
        save()
    }

    func clear() {
        entries = []
        save()
    }

    /// As on a fresh install: nothing recorded, and recording on.
    func eraseAll() {
        clear()
        isRecording = true
    }

    private func save() {
        if entries.isEmpty {
            defaults.removeObject(forKey: Self.key)
        } else if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
