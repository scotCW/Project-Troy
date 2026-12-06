# AGENTS.md

Troy TV: an unofficial tvOS client for Odysee. SwiftUI, tvOS 17+, Swift 6 with `MainActor` default isolation, no dependencies. Plan and status: `docs/v1-plan.md`.

## Layout

- `Troy.xcodeproj`: hand-maintained, uses file-system synchronized groups (objectVersion 77), so new files under `Troy/` and `TroyTests/` are picked up without editing the project.
- `Troy/Odysee/`: the only code that talks to Odysee (`OdyseeAPI`) and the decoded models.
- `Troy/Home`, `Troy/Search`, `Troy/Player`: screens.
- `TroyTests/`: Swift Testing; decoding fixtures are trimmed real responses.
- `Config/Signing.xcconfig`: the project's base config. It includes the git-ignored `Config/Local.xcconfig` for `DEVELOPMENT_TEAM`; never commit a Team ID to the project file.
- Project object IDs follow `A1000000000000000000xxxx`; check an ID is unused before adding one, or Xcode reports the project as damaged.

## Commands

```bash
xcodebuild -project Troy.xcodeproj -scheme Troy -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' test
```

`TroyUITests` runs Apple's accessibility audit on Home, Search, a channel page, About and the Report screen. It needs the network, so CI runs `-only-testing:TroyTests`; run the audit locally before changing views. On tvOS the audit catches missing labels but not low contrast (a planted 0.12-grey-on-black text passed), so check contrast by eye. To type into the search field, move focus down onto the inline keyboard first; pressing select there types the focused key. The simulator (and `XCUIRemote`) can't long-press, so card context menus can't be tested there; Report and Hide are also in the player's More (…) menu, which the audit test uses (press up from the scrubber to reach it).

Without a tvOS simulator runtime, a quick type check:

```bash
xcrun --sdk appletvsimulator swiftc -typecheck -swift-version 6 -default-isolation MainActor -target arm64-apple-tvos17.0-simulator $(find Troy -name '*.swift')
```

## Odysee pitfalls

- JSON-RPC goes to `https://api.na-backend.odysee.com/api/v1/proxy?m=<method>`; public browsing needs no auth. Responses are snake_case; `OdyseeAPI.decoder` converts them.
- Always list videos through `claim_search` (with `not_tags: ["mature"]`). It drops what Odysee filters; trending or search results that skip it pull in spam and blocked items whose streams return 401.
- Resolution choice: transcoded videos have an HLS ladder (`<stream path>/master.m3u8`: 1080p/720p/360p/144p), but odysee.com only switches to it when a HEAD on `streaming_url` redirects there, and that HEAD returns 401 to Troy without browser headers. Building the playlist URL by hand also plays streams whose MP4 is refused (checked 2026-12-05), so don't, unless Odysee says otherwise.
- `get` returns `streaming_url` (`player.odycdn.com/v6/streams/...mp4`). A 401 means Odysee refused that stream: show an error, never retry with spoofed headers.
- Shorts: `claim_search` takes `exclude_shorts: true`; lighthouse search takes `exclude_shorts=true&exclude_shorts_aspect_ratio_lte=0.8&exclude_shorts_duration_lte=180` (odysee.com's own values).
- A refused stream reaches AVPlayer as `URLError.userAuthenticationRequired` (-1013) within a second. Watch `AVPlayerItem.status` with classic KVO (`settledStatus()`); Combine's `publisher(for: \.status).values` never delivered the failure on tvOS 26.2.
- Thumbnails go through `Thumbnail`, not `AsyncImage`: AsyncImage never retries, and on a real Apple TV whole rows stayed blank.
- A cancelled URLSession request throws `URLError.cancelled`, not `CancellationError`; check `Task.isCancelled` in catch clauses so a cancelled load never shows an error.
- Home rows are fetched by `HomeView` itself, four at a time, and shown in order (a row appears once every row above it is done). Don't move loading into each lazy row: those tasks get cancelled offscreen and rows silently disappear.
- Home rows come from `https://odysee.com/$/api/content/v2/get` (`data.<lang>.categories`), keys already camelCase.
- `api.odysee.com` is Odysee's internal API (accounts, follows, views). Re-check behaviour against Odysee's own clients before relying on an endpoint.
- Sign-in will use the OAuth device flow on `sso.odysee.com` with Troy's own client ID (not yet issued). Never borrow another client's ID, and never log tokens.

## Branding

Never use "Odysee" in the app name, icon or UI branding; "for Odysee" in descriptions is fine. Keep the "unofficial" notice in the README and, later, the About screen.
