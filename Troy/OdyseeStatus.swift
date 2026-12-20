import Foundation
import Network
import Observation
import os

/// Notices when Odysee seems to have gone away, so Troy can say so plainly instead of showing
/// "Odysee isn't responding" on every screen forever. Troy can't show or play anything without Odysee.
///
/// One failed check is an outage, not a shutdown: only a second failure at least `confirmAfter` later,
/// with no answer from Odysee in between, counts. Failures only count while this Apple TV is online.
/// It makes no requests of its own: it watches the ones Troy already makes to Odysee.
@Observable
final class OdyseeStatus {
    static let confirmAfter: TimeInterval = 6 * 60 * 60

    /// When Odysee first failed to answer, if it hasn't answered since. Kept between launches.
    private(set) var unreachableSince: Date?
    /// Odysee has failed twice, `confirmAfter` apart, with no answer between.
    private(set) var seemsGone = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let isOnline: () -> Bool
    @ObservationIgnored private var monitor: NWPathMonitor?

    private static let key = "odyseeUnreachableSince"
    /// Everything this type keeps in UserDefaults.
    static let storedKeys = [key]

    /// The status `OdyseeAPI` reports to; set by `TroyApp`, nil in unit tests.
    static var current: OdyseeStatus?

    /// `isOnline` is for tests; by default the system's network monitor answers, without making a request.
    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init, isOnline: (() -> Bool)? = nil) {
        self.defaults = defaults
        self.now = now
        unreachableSince = defaults.object(forKey: Self.key) as? Date
        if let isOnline {
            self.isOnline = isOnline
        } else {
            let online = OSAllocatedUnfairLock(initialState: false)
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in online.withLock { $0 = path.status == .satisfied } }
            monitor.start(queue: DispatchQueue(label: "app.Troy-TV.network"))
            self.monitor = monitor
            self.isOnline = { online.withLock { $0 } }
        }
    }

    deinit { monitor?.cancel() }

    /// What a request to Odysee ended with: nil when it got an answer.
    func observe(_ error: Error?) {
        guard let error else { return answered() }
        if Self.meansOdyseeAnswered(error) { return answered() }
        guard Self.meansUnreachable(error), isOnline() else { return }
        let now = now()
        guard let since = unreachableSince else {
            unreachableSince = now
            defaults.set(now, forKey: Self.key)
            return
        }
        if now.timeIntervalSince(since) >= Self.confirmAfter { seemsGone = true }
    }

    /// As on a fresh install.
    func eraseAll() {
        unreachableSince = nil
        seemsGone = false
        defaults.removeObject(forKey: Self.key)
    }

    private func answered() {
        guard unreachableSince != nil || seemsGone else { return }
        eraseAll()
    }

    /// Odysee's servers can't be found or reached, fail, or something else answers in their place (a parked domain).
    /// Not: this Apple TV being offline, a cancelled request, Odysee being busy (429) or refusing one video.
    static func meansUnreachable(_ error: Error) -> Bool {
        switch error {
        case let error as URLError:
            [.cannotFindHost, .dnsLookupFailed, .cannotConnectToHost, .timedOut, .badServerResponse,
             .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot].contains(error.code)
        case OdyseeAPI.APIError.badResponse(let status): status >= 500 || status == 404 || status == 410
        case OdyseeAPI.APIError.notOdysee: true
        default: false
        }
    }

    /// Odysee replied, even if with an error of its own.
    private static func meansOdyseeAnswered(_ error: Error) -> Bool {
        switch error {
        case OdyseeAPI.APIError.badResponse(let status): !(status >= 500 || status == 404 || status == 410)
        case OdyseeAPI.APIError.rpc, is DecodingError: true
        default: false
        }
    }
}
