import Foundation
import Testing
@testable import Troy

/// When Troy decides Odysee may have shut down: two failures at least 6 hours apart, online, with no answer between.
@MainActor
struct OdyseeStatusTests {
    private let defaults = UserDefaults(suiteName: "OdyseeStatusTests-\(UUID().uuidString)")!
    private final class Clock { var now = Date(timeIntervalSince1970: 1_800_000_000) }
    private let clock = Clock()
    private let unreachable = URLError(.cannotFindHost)

    private func status(online: Bool = true) -> OdyseeStatus {
        OdyseeStatus(defaults: defaults, now: { [clock] in clock.now }, isOnline: { online })
    }

    private func wait(hours: Double) { clock.now += hours * 3600 }

    @Test func oneFailureIsAnOutageNotAShutdown() {
        let status = status()
        status.observe(unreachable)
        #expect(status.unreachableSince == clock.now)
        #expect(!status.seemsGone)
        wait(hours: 5.9)
        status.observe(unreachable)
        #expect(!status.seemsGone)
    }

    @Test func twoFailuresSixHoursApartAreAShutdown() {
        let status = status()
        let first = clock.now
        status.observe(unreachable)
        wait(hours: 6)
        status.observe(OdyseeAPI.APIError.badResponse(503))
        #expect(status.seemsGone)
        #expect(status.unreachableSince == first)
    }

    @Test func theFirstFailureIsRememberedAcrossLaunches() {
        status().observe(unreachable)
        wait(hours: 24)
        let relaunched = status()
        #expect(!relaunched.seemsGone)
        relaunched.observe(URLError(.timedOut))
        #expect(relaunched.seemsGone)
    }

    @Test(arguments: [nil, OdyseeAPI.APIError.badResponse(429), OdyseeAPI.APIError.badResponse(400),
                      OdyseeAPI.APIError.badResponse(401), OdyseeAPI.APIError.rpc("x")] as [Error?])
    func anyAnswerFromOdyseeClearsIt(answer: Error?) {
        let status = status()
        status.observe(unreachable)
        wait(hours: 7)
        status.observe(unreachable)
        #expect(status.seemsGone)
        status.observe(answer)
        #expect(!status.seemsGone && status.unreachableSince == nil)
        #expect(defaults.object(forKey: "odyseeUnreachableSince") == nil)
    }

    @Test func failuresWhileOfflineDontCount() {
        let offline = status(online: false)
        offline.observe(unreachable)
        #expect(offline.unreachableSince == nil)
    }

    @Test(arguments: [URLError(.notConnectedToInternet), URLError(.networkConnectionLost), URLError(.cancelled),
                      URLError(.userAuthenticationRequired), PlaybackRefused()] as [Error])
    func otherErrorsDontCountOrClear(error: Error) {
        let status = status()
        status.observe(error)
        #expect(status.unreachableSince == nil)
        status.observe(unreachable)
        let since = status.unreachableSince
        status.observe(error)
        #expect(status.unreachableSince == since)
    }

    @Test(arguments: [URLError(.cannotFindHost), URLError(.dnsLookupFailed), URLError(.cannotConnectToHost), URLError(.timedOut),
                      URLError(.serverCertificateUntrusted), OdyseeAPI.APIError.badResponse(500), OdyseeAPI.APIError.badResponse(404),
                      OdyseeAPI.APIError.badResponse(410), OdyseeAPI.APIError.notOdysee] as [Error])
    func unreachableErrorsCount(error: Error) {
        #expect(OdyseeStatus.meansUnreachable(error))
    }

    @Test func notOdyseeSaysOdyseeIsntResponding() {
        #expect(Problem(OdyseeAPI.APIError.notOdysee).title == "Odysee isn't responding")
    }
}
