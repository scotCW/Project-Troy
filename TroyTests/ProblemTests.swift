import Foundation
import Testing
@testable import Troy

struct ProblemTests {
    @Test(arguments: [URLError.Code.notConnectedToInternet, .networkConnectionLost])
    func offline(code: URLError.Code) {
        #expect(Problem(URLError(code)).title == "You're offline")
    }

    @Test func serverTrouble() {
        #expect(Problem(URLError(.timedOut)).title == "Odysee isn't responding")
        #expect(Problem(OdyseeAPI.APIError.badResponse(503)).title == "Odysee isn't responding")
    }

    @Test func refusedVideo() {
        #expect(Problem(PlaybackRefused()).title == "This video isn't available")
        #expect(Problem(OdyseeAPI.APIError.badResponse(401)).title == "This video isn't available")
        // What AVPlayer actually reports when Odysee's CDN answers 401 (checked 2026-12-04).
        #expect(Problem(URLError(.userAuthenticationRequired)).title == "This video isn't available")
    }

    @Test func rateLimited() {
        #expect(Problem(OdyseeAPI.APIError.badResponse(429)).title == "Odysee is busy")
    }

    // A rejected request isn't a video problem; it used to read "This video isn't available" in search.
    @Test func badRequestIsNotARefusal() {
        #expect(Problem(OdyseeAPI.APIError.badResponse(400)).title == "Odysee couldn't do that")
    }

    @Test func odyseeErrorTextIsNotShown() {
        let problem = Problem(OdyseeAPI.APIError.rpc("internal: something misleading"))
        #expect(!problem.message.contains("misleading"))
    }

    @Test func unreadableReply() throws {
        let error = #expect(throws: DecodingError.self) { try JSONDecoder().decode(Int.self, from: Data("{}".utf8)) }
        #expect(Problem(try #require(error)).title == "Unexpected reply from Odysee")
    }
}
