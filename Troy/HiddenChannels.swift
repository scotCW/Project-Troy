import Foundation
import Observation

/// Channels the viewer chose to hide. App Store guideline 1.2 asks apps showing user uploads for a way to block
/// abusive users. Troy has no account to sync with, so the list stays on this Apple TV.
@Observable
final class HiddenChannels {
    /// Channel claim ID → title, so About can say how many are hidden.
    private(set) var titles: [String: String]
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "hiddenChannels"
    /// Everything this type keeps in UserDefaults.
    static let storedKeys = [key]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        titles = defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    func hide(_ channel: ChannelSummary) {
        titles[channel.id] = channel.title
        save()
    }

    func show(_ channelID: String) {
        titles[channelID] = nil
        save()
    }

    func showAll() {
        titles = [:]
        save()
    }

    /// As on a fresh install.
    func eraseAll() {
        titles = [:]
        defaults.removeObject(forKey: Self.key)
    }

    func contains(_ channelID: String) -> Bool { titles[channelID] != nil }

    func allows(_ video: Claim) -> Bool {
        video.signingChannel.map { !contains($0.claimId) } ?? true
    }

    private func save() { defaults.set(titles, forKey: Self.key) }
}
