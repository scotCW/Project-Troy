import Foundation
import os

/// Talks to Odysee's public endpoints. Browsing needs no account; see docs/v1-plan.md for the endpoints and why they were chosen.
struct OdyseeAPI {
    var session: URLSession = .shared

    static let proxyURL = URL(string: "https://api.na-backend.odysee.com/api/v1/proxy")!
    static let homeURL = URL(string: "https://odysee.com/$/api/content/v2/get")!
    static let searchURL = URL(string: "https://lighthouse.odysee.tv/search")!

    // Odysee's own clients hide these from general browsing.
    static let hiddenTags = ["mature"]

    // Troy has no vertical Shorts player, so Shorts are always hidden. Thresholds match odysee.com's "hide shorts" setting.
    static let shortsAspectRatioAtMost = "0.8"
    static let shortsDurationAtMost = "180"

    enum APIError: LocalizedError {
        case rpc(String)
        case badResponse(Int)
        /// The reply wasn't JSON at all: something other than Odysee answered (an error page, a parked domain).
        case notOdysee

        var errorDescription: String? {
            switch self {
            case .rpc(let message): message
            case .badResponse(let status): "Odysee returned HTTP \(status)."
            case .notOdysee: "Odysee's address answered with something other than Odysee."
            }
        }
    }

    /// Only the UI tests set this (`-TroySimulateOutage YES`): every request goes to an address that never resolves.
    static var simulateOutage = false

    // MARK: Home

    func homeCategories(language: String = "en") async throws -> [HomeCategory] {
        struct Response: Decodable {
            let data: [String: Section]
            struct Section: Decodable { let categories: [String: HomeCategory] }
        }
        let response: Response = try await get(Self.homeURL)
        let section = response.data[language] ?? response.data["en"]
        return (section.map { Array($0.categories.values) } ?? [])
            .filter { !($0.channelIds ?? []).isEmpty }
            .sorted { ($0.sortOrder ?? .max, $0.label) < ($1.sortOrder ?? .max, $1.label) }
    }

    /// Recent videos for a home row, mirroring how odysee.com fills the same row.
    func videos(for category: HomeCategory, page: Int = 1) async throws -> [Claim] {
        var params = videoFilters(page: page, pageSize: category.pageSize ?? 24)
        params["channel_ids"] = category.channelIds ?? []
        params["order_by"] = ["release_time"]
        if let limit = category.channelLimit.flatMap(Int.init) {
            params["limit_claims_per_channel"] = limit
        }
        if let days = category.daysOfContent {
            params["release_time"] = ">\(Self.releasedSince(days: days))"
        }
        return try await claimSearch(params)
    }

    /// The Unix time `days` ago. Clamped, so a strange value in Odysee's home config can't overflow and crash.
    static func releasedSince(days: Int, now: Date = .now) -> Int {
        Int(now.timeIntervalSince1970) - min(max(days, 0), 36_500) * 86_400
    }

    /// The newest videos from one channel.
    func videos(inChannel channelID: String, page: Int, pageSize: Int) async throws -> [Claim] {
        var params = videoFilters(page: page, pageSize: pageSize)
        params["channel_ids"] = [channelID]
        params["order_by"] = ["release_time"]
        return try await claimSearch(params)
    }

    // MARK: Search

    func search(_ text: String, size: Int = 30) async throws -> [Claim] {
        let ids = try await lighthouse(text, size: size, [
            .init(name: "claimType", value: "file"),
            .init(name: "mediaType", value: "video"),
            .init(name: "free_only", value: "true"),
            .init(name: "exclude_shorts", value: "true"),
            .init(name: "exclude_shorts_aspect_ratio_lte", value: Self.shortsAspectRatioAtMost),
            .init(name: "exclude_shorts_duration_lte", value: Self.shortsDurationAtMost),
        ])
        guard !ids.isEmpty else { return [] }
        var params = videoFilters(page: 1, pageSize: ids.count)
        params["claim_ids"] = ids
        return ranked(try await claimSearch(params), by: ids)
    }

    func searchChannels(_ text: String, size: Int = 12) async throws -> [Claim] {
        let ids = try await lighthouse(text, size: size, [.init(name: "claimType", value: "channel")])
        guard !ids.isEmpty else { return [] }
        return ranked(try await claimSearch([
            "claim_ids": ids,
            "claim_type": ["channel"],
            "not_tags": Self.hiddenTags,
            "page_size": ids.count,
            "no_totals": true,
        ]), by: ids)
    }

    /// Claim IDs from Odysee's search engine, best match first.
    private func lighthouse(_ text: String, size: Int, _ filters: [URLQueryItem]) async throws -> [String] {
        struct Hit: Decodable { let claimId: String }
        do {
            let hits: [Hit] = try await get(Self.lighthouseURL(text, size: size, filters))
            return hits.map(\.claimId)
        } catch APIError.badResponse(400) {
            // The search engine rejects queries it can't use (fewer than 3 letters, only symbols): no results, not an error.
            return []
        }
    }

    static func lighthouseURL(_ text: String, size: Int, _ filters: [URLQueryItem]) -> URL {
        var components = URLComponents(url: searchURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            .init(name: "s", value: text),
            .init(name: "size", value: String(size)),
            .init(name: "from", value: "0"),
            .init(name: "nsfw", value: "false"),
        ] + filters
        // URLComponents leaves `+` alone, and servers read it as a space: "c++" would arrive as "c  ".
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url!
    }

    /// claim_search drops anything Odysee filters; keep the search engine's ranking for the rest.
    private func ranked(_ claims: [Claim], by ids: [String]) -> [Claim] {
        let rank = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return claims.sorted { rank[$0.claimId, default: .max] < rank[$1.claimId, default: .max] }
    }

    // MARK: Playback

    func streamingURL(for claim: Claim) async throws -> URL {
        struct Result: Decodable { let streamingUrl: String }
        let result: Result = try await rpc("get", ["uri": claim.permanentURL])
        // Only hand AVPlayer a stream from Odysee's own CDN, over TLS.
        guard let url = URL(string: result.streamingUrl), url.scheme == "https",
              let host = url.host()?.lowercased(), host == "odycdn.com" || host.hasSuffix(".odycdn.com")
        else { throw PlaybackRefused() }
        return url
    }

    // MARK: Plumbing

    private func videoFilters(page: Int, pageSize: Int) -> [String: Any] {
        [
            "page": page,
            "page_size": pageSize,
            "claim_type": ["stream"],
            "stream_types": ["video"],
            "has_source": true,
            "fee_amount": "<=0",
            "not_tags": Self.hiddenTags,
            "exclude_shorts": true,
            "no_totals": true,
        ]
    }

    private func claimSearch(_ params: [String: Any]) async throws -> [Claim] {
        struct Page: Decodable { let items: [Claim] }
        let page: Page = try await rpc("claim_search", params)
        return page.items
    }

    func rpc<T: Decodable>(_ method: String, _ params: [String: Any]) async throws -> T {
        var components = URLComponents(url: Self.proxyURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [.init(name: "m", value: method)]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json-rpc", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0", "method": method, "params": params, "id": 1,
        ])

        let envelope: RPCEnvelope<T> = try await send(request)
        if let error = envelope.error { throw APIError.rpc(error.message) }
        guard let result = envelope.result else { throw APIError.rpc("Odysee returned an empty response.") }
        return result
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        try await send(URLRequest(url: url))
    }

    /// Every request to Odysee goes through here, and its outcome goes to `OdyseeStatus`.
    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        var request = request
        if Self.simulateOutage { request.url = URL(string: "https://outage.troy-tv.invalid/")! }
        do {
            let value: T = try await exchange(request)
            OdyseeStatus.current?.observe(nil)
            return value
        } catch {
            // URLSession reports cancellation as URLError.cancelled; a cancelled request says nothing about Odysee.
            if !Task.isCancelled { OdyseeStatus.current?.observe(error) }
            throw error
        }
    }

    private func exchange<T: Decodable>(_ request: URLRequest) async throws -> T {
        // Logs the path only: queries are the viewer's searches, and a future auth token must never reach a log.
        let endpoint = request.url.map { "\($0.host() ?? "")\($0.path())" } ?? "?"
        let (data, response) = try await session.data(for: request)
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            Self.report("\(endpoint) returned HTTP \(status)")
            throw APIError.badResponse(status)
        }
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            Self.report("\(endpoint) reply didn't decode: \(error)")
            guard (try? JSONSerialization.jsonObject(with: data)) != nil else { throw APIError.notOdysee }
            throw error
        }
    }

    private static let log = Logger(subsystem: "app.Troy-TV", category: "api")

    private static func report(_ message: String) {
        log.error("\(message, privacy: .public)")
        #if DEBUG
        // Also on stderr, so `devicectl device process launch --console` shows it from a real Apple TV.
        FileHandle.standardError.write(Data("Troy API: \(message)\n".utf8))
        #endif
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()
}

private struct RPCEnvelope<T: Decodable>: Decodable {
    let result: T?
    let error: Message?

    struct Message: Decodable { let message: String }
}
