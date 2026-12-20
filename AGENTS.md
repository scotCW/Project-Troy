# AGENTS.md

Troy TV: an unofficial tvOS client for Odysee. SwiftUI, tvOS 17+, Swift 6 with `MainActor` default isolation, no dependencies. Plan and status: `docs/v1-plan.md`.

## Layout

- `Troy.xcodeproj`: hand-maintained, uses file-system synchronized groups (objectVersion 77), so new files under `Troy/` and `TroyTests/` are picked up without editing the project.
- `Troy/Odysee/`: the only code that talks to Odysee (`OdyseeAPI`) and the decoded models.
- `Troy/Home`, `Troy/Search`, `Troy/Channel`, `Troy/Video`, `Troy/Player`: screens. Home and Search each have a NavigationStack of `Route`s; cards open screens through the `navigate` environment action, not their own covers.
- `WatchHistory`, `HiddenChannels`, `HomeLayout` and `OdyseeStatus`: the only stored data, in UserDefaults (keys `watchHistory`, `watchHistoryPaused`, `hiddenChannels`, `homeLayout`, `odyseeUnreachableSince`; tvOS has no lasting file storage). Keep history small; it drops descriptions and caps at 200 videos.
- Anything that makes Troy different after a relaunch (including history being recorded) must be changeable in Settings and undone by Settings → Erase All Data. A new stored value goes in its type's `storedKeys` and `eraseAll()`; `StoredDataTests` checks nothing is left behind.
- `HomeLayout`: the order of Home's rows and which are off. Troy's own rows (Continue Watching; later Following) have `troy.` ids; the rest are Odysee's category ids, merged in whenever the categories load.
- `TroyTests/`: Swift Testing; decoding fixtures are trimmed real responses.
- `Config/Signing.xcconfig`: the project's base config. It includes the git-ignored `Config/Local.xcconfig` for `DEVELOPMENT_TEAM`; never commit a Team ID to the project file.
- Project object IDs follow `A1000000000000000000xxxx`; check an ID is unused before adding one, or Xcode reports the project as damaged.

## Commands

```bash
xcodebuild -project Troy.xcodeproj -scheme Troy -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' test
```

`TroyUITests` runs Apple's accessibility audit on Home, Search, a channel page, a video's detail screen, Continue Watching, Settings, About and the Report screen. It needs the network, so CI runs `-only-testing:TroyTests`; run the audit locally before changing views. On tvOS the audit catches missing labels but not low contrast (a planted 0.12-grey-on-black text passed), so check contrast by eye. To type into the search field, move focus down onto the inline keyboard first; pressing select there types the focused key. The simulator (and `XCUIRemote`) can't long-press, so card context menus can't be tested there; Report and Hide are also in the player's More (…) menu, which the audit test uses (press up from the scrubber to reach it). The detail screen stays in the accessibility tree under the player and updates as history saves, so wait for focus, not existence, after closing the player.

The UI tests launch with `-TroyMuted YES` (the player is muted) and `-TroyResetForTests YES` (`TroyApp` clears the stored keys before creating the stores), so no test inherits another's state. Use `goToTab(_:)` to change tabs: Menu while the tab bar has focus leaves the app. Use `choose(_:)` for dialog buttons: a confirmation dialog with a message lays its buttons out side by side, not stacked.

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
- A refused stream reaches AVPlayer as `URLError.userAuthenticationRequired` (-1013) within a second. A file the CDN serves only the start of (401 for the rest, where an MP4 may keep its index) fails as `URLError.unknown` (-1) with CoreMedia's HTTP 401 (-16840) underneath; `PlaybackRefused.reason(for:)` treats both as refusals. Watch `AVPlayerItem.status` with classic KVO (`settledStatus()`); Combine's `publisher(for: \.status).values` never delivered the failure on tvOS 26.2.
- Thumbnails go through `Thumbnail`, not `AsyncImage`: AsyncImage never retries, and on a real Apple TV whole rows stayed blank.
- Every request to Odysee goes through `OdyseeAPI.send`, which reports its outcome to `OdyseeStatus` (the "Odysee may have shut down" notice: two failures 6 hours apart while online, cleared by any answer). Don't call Odysee around it. `-TroySimulateOutage YES` (UI tests) sends every request to an address that never resolves.
- A cancelled URLSession request throws `URLError.cancelled`, not `CancellationError`; check `Task.isCancelled` in catch clauses so a cancelled load never shows an error.
- Home rows are fetched by `HomeView` itself, only the ones `HomeLayout` has on, four at a time, and shown in order (a row appears once every row above it is done). Don't move loading into each lazy row: those tasks get cancelled offscreen and rows silently disappear.
- Home rows come from `https://odysee.com/$/api/content/v2/get` (`data.<lang>.categories`), keys already camelCase.
- `api.odysee.com` is Odysee's internal API (accounts, follows, views). Re-check behaviour against Odysee's own clients before relying on an endpoint.
- Sign-in will use the OAuth device flow on `sso.odysee.com` with Troy's own client ID (not yet issued). Never borrow another client's ID, and never log tokens.

## Branding

Never use "Odysee" in the app name, icon or UI branding; "for Odysee" in descriptions is fine. Keep the "unofficial" notice in the README and, later, the About screen.
