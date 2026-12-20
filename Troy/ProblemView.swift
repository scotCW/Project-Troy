import SwiftUI

/// Odysee's CDN refused a stream (e.g. HTTP 401). AVPlayer only reports a generic failure, so the player raises this instead.
struct PlaybackRefused: Error {
    /// What to show for a failed player item. Network trouble keeps its own message; anything else is a refusal.
    static func reason(for itemError: Error?) -> Error {
        // AVFoundation sometimes wraps the URL error.
        let underlying = (itemError as NSError?)?.underlyingErrors.first
        guard let urlError = (itemError as? URLError) ?? (underlying as? URLError) else { return PlaybackRefused() }
        // A 401 partway into the file (the CDN served the start, then refused the rest, where this MP4 keeps its index)
        // arrives as an "unknown error" URL error with CoreMedia's HTTP 401 (-16840) underneath. Checked 2026-12-16.
        return urlError.code == .unknown ? PlaybackRefused() : urlError
    }
}

/// Turns an error into something a viewer can act on: what happened and whether retrying can help.
struct Problem {
    let title: String
    let message: String
    let systemImage: String

    init(_ error: Error) {
        switch error {
        case let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code):
            self.init("You're offline", "Check this Apple TV's network connection, then try again.", "wifi.slash")
        case let error as URLError where [.timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed].contains(error.code):
            self.init("Odysee isn't responding", "Odysee's servers didn't answer. Try again in a moment.", "exclamationmark.icloud")
        case OdyseeAPI.APIError.notOdysee:
            self.init("Odysee isn't responding", "Odysee's address didn't answer as Odysee. Try again in a moment.", "exclamationmark.icloud")
        case OdyseeAPI.APIError.badResponse(let status) where status >= 500:
            self.init("Odysee isn't responding", "Odysee's servers reported a problem. Try again in a moment.", "exclamationmark.icloud")
        case OdyseeAPI.APIError.badResponse(429):
            self.init("Odysee is busy", "Odysee asked Troy to slow down. Wait a moment, then try again.", "hourglass")
        case _ where Self.isRefusal(error):
            self.init("This video isn't available", "Odysee won't stream it right now. It may have been removed or restricted.", "play.slash")
        // Odysee's own error text is not shown: it is written for developers and can be misleading.
        case OdyseeAPI.APIError.rpc, OdyseeAPI.APIError.badResponse:
            self.init("Odysee couldn't do that", "Odysee reported a problem with this request. Try again in a moment.", "exclamationmark.icloud")
        case is DecodingError:
            self.init("Unexpected reply from Odysee", "Troy couldn't read Odysee's response. Troy may need an update.", "exclamationmark.triangle")
        default:
            self.init("Something went wrong", error.localizedDescription, "exclamationmark.triangle")
        }
    }

    private static func isRefusal(_ error: Error) -> Bool {
        switch error {
        // AVPlayer reports Odysee's CDN refusing a stream (HTTP 401) as userAuthenticationRequired.
        case let error as URLError: [.userAuthenticationRequired, .noPermissionsToReadFile, .fileDoesNotExist, .resourceUnavailable].contains(error.code)
        case is PlaybackRefused: true
        case OdyseeAPI.APIError.badResponse(let status): [401, 403, 404, 410].contains(status)
        default: false
        }
    }

    private init(_ title: String, _ message: String, _ systemImage: String) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
    }
}

struct ProblemView: View {
    let error: Error
    let retry: () -> Void

    var body: some View {
        let problem = Problem(error)
        ContentUnavailableView {
            Label(problem.title, systemImage: problem.systemImage)
        } description: {
            Text(problem.message)
        } actions: {
            Button("Try Again", action: retry)
        }
    }
}

/// Shown in place of Home (and Search's results) once `OdyseeStatus` thinks Odysee has gone away.
struct OdyseeGoneView: View {
    let since: Date?
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Odysee May Have Shut Down", systemImage: "exclamationmark.icloud")
        } description: {
            Text(message)
        } actions: {
            Button("Try Again", action: retry)
        }
    }

    private var message: String {
        let since = since.map { " since \($0.formatted(date: .long, time: .shortened))" } ?? " for several hours"
        return "Troy hasn't been able to reach Odysee\(since). Troy is an unofficial app for Odysee and can't show or play anything without it. Your watch history and settings are kept, in case Odysee comes back."
    }
}
