# Troy TV v1 plan

Troy is an **unofficial, third-party** Apple TV app for watching Odysee. It is not made, endorsed or supported by Odysee Inc. Odysee lists "Apple TV app development" as an open contribution track at <https://odysee.com/$/contribute>, and an official app may appear; Troy stays independent and must never look like that app.

Stack: SwiftUI, tvOS 17+, Swift 6, no third-party dependencies, no server of its own.

## Milestones

### 1. MVP (before the first push to GitHub)

- [x] Home: Odysee's curated rows (Tech, Gaming, Music, ...) from `/$/api/content/v2/get`, each filled with `claim_search` the same way odysee.com does.
- [x] Search: Odysee's search service (lighthouse) for IDs, then `claim_search` for the details, so anything Odysee filters stays out.
- [x] Playback: `get` returns the streaming URL, played with `AVPlayerViewController` (system transport bar, Siri Remote gestures, title metadata in the info panel).
- [x] Run on the tvOS simulator: home rows, focus, playback and back all work. Search results were checked through the app's API code; typing in the simulator's on-screen keyboard still needs a manual check.
- [x] Clear error states with Try Again: offline, Odysee not responding, a video Odysee refuses to stream, an unreadable reply.
- [x] Placeholder app icon and Top Shelf image (Playfair Display wordmark, OFL).
- [x] Hide Shorts everywhere, the same way odysee.com's "hide shorts" setting does.

### 2. Channels (done in 0.1.0)

- [x] Search finds channels as well as videos.
- [x] Channel page: avatar, name, videos (newest first), loading more while scrolling. A banner can come later.
- [x] Hold select on a video for "Go to <channel>".
- [x] About tab: version, unofficial notice, privacy and content summary.
- [x] Report and Hide channel (App Store guideline 1.2), in the card's long-press menu and the player's More (…) menu; hidden channels are kept on the device and shown again from Settings.
- [x] Privacy manifest (`PrivacyInfo.xcprivacy`): no tracking, no collected data, UserDefaults (CA92.1).

### 3. Fixes from the 0.1.0 security review

- [x] Thumbnails: the optimizer URL is always rebuilt at Troy's own size, even when the uploader's thumbnail already points at the optimizer, and the source URL is percent-encoded whole (the optimizer accepts that form; base64 returned 404), so `?` or `#` can't cut it short.
- [x] Thumbnails are decoded with ImageIO at most 1280 px on the long side, off the main thread; downloads over 5 MB and images over 40 megapixels are refused.
- [x] Home config: `daysOfContent` is clamped, so a bad value can't overflow and crash at launch.
- [x] Search: `+` is encoded, so "c++" reaches lighthouse intact.

### 4. Resume and watch history (needs nothing from Odysee)

Kept on the device only, like hidden channels. tvOS gives apps no lasting file storage, so this lives in UserDefaults (`WatchHistory`), which has a small size limit: the 200 most recent videos, without descriptions (about 100 KB when full).

- [x] Each entry: the video (title, channel, thumbnail, length; enough to show and play it again), position, duration, watched, last updated.
- [x] The player saves the position every 10 seconds, and when it closes or the app leaves the foreground.
- [x] Under 30 seconds watched isn't saved. The end of a video (its last 5%, at least 15 seconds and at most a minute) marks it watched and forgets the position.
- [x] Resume or Start Over on the video detail screen; the player seeks before it starts playing.
- [x] Cards show a progress bar and a watched mark; VoiceOver says how much is left, or "watched".
- [x] Home shows a "Continue Watching" row first (up to 20 videos). Hold select on one of its cards to remove it.
- [x] Settings tab: "Clear Watch History" (choose, then confirm), and the hidden channels, each of which can be shown again (or all at once).
- [x] Home Screen in Settings: turn any row off (Continue Watching and each of Odysee's categories), turn them all off or on, move rows up, down, to the top or bottom, and Reset to Odysee's order. Kept on the device; Home only fetches the rows that are on, and says so when every row is off.
- [x] Moving a row the Home Screen way: hold select on it (or choose Move), swipe up or down, then press select or Menu. The other rows, the Rows text and the tab bar can't take focus meanwhile, so the swipes only move the row, and the list scrolls with it in one animation. Checked on a real Apple TV.
- [x] At the end of a video the player closes and goes back to its detail screen (now marked watched, focus on Play), as the Apple TV app does, instead of pausing on the first frame.
- [x] Settings: Home's rows move to a Home Screen Rows screen of their own, so Watch History, Hidden Channels and Erase All Data aren't below a long list of categories.
- [x] Settings → Watch History: Record Watch History can be turned off (nothing new is recorded or updated until it's on again).
- [x] Settings → Erase All Data (choose, then confirm): puts Troy back as first installed, including the shared HTTP cache. Rule: anything that changes Troy after a relaunch is changeable in Settings and undone by this.
- [x] About's privacy text says history stays on the Apple TV and Settings clears it. The published privacy policy needs the same update when this ships.

### 5. Video detail screen

- [x] Selecting a card opens a detail screen instead of playing at once: thumbnail with progress, title, channel (opens the channel; from a channel page it goes back to it), length, release date, description (select it for the full text).
- [x] Buttons: Play, or Resume from … and Start Over; Report; Hide Channel. Focus returns to Play/Resume when the player closes.
- [x] The long-press menu stays on cards for quick access.

### 6. Top Shelf extension (0.3.0, needs nothing from Odysee)

When Troy sits in the top row of the Apple TV Home Screen, the Top Shelf shows Continue Watching instead of the static banner.

- A Top Shelf extension (`TVTopShelfContentProvider`) with a sectioned row of up to 10 videos from Continue Watching: thumbnail, title, and progress. Selecting one opens Troy on that video's detail screen; Play opens the player at the saved position.
- The extension reads watch history from an App Group (`UserDefaults(suiteName:)`), so `WatchHistory` moves to the shared suite. Existing history is copied over once on first launch, then removed from the old location. The App Group has to be registered in the release account before 0.3.0 is signed.
- Troy tells tvOS to refresh the Top Shelf (`TVTopShelfContentProvider.topShelfContentDidChange()`) when history changes, is cleared or erased.
- With no history, or with recording off and nothing left, the Top Shelf falls back to the static banner.
- Settings → Watch History: "Show in Top Shelf" (on by default), since the Top Shelf is visible to anyone in the room. Kept in the shared suite, in `storedKeys`, and reset by Erase All Data.
- The extension is read-only and makes no network requests of its own beyond loading thumbnails through Odysee's optimizer, the same as the app.
- Tests: the shared-suite migration, the Top Shelf item list (order, cap, watched videos left out), and that Erase All Data clears the shared suite.
- Privacy policy, About text and privacy manifest mention the Top Shelf before release.

### 7. If Odysee shuts down (0.2.3, needs nothing from Odysee)

Engineers who worked on Odysee have said they no longer work there (#3589, 2026-12-20), its repositories went quiet in October, and support doesn't answer. If Odysee goes away, Troy should say so plainly (the README explains why) instead of showing "Odysee isn't responding" on every screen forever.

- [x] Troy counts a failure only when this Apple TV is online (`NWPathMonitor` says the network is up; it makes no request) and Odysee itself fails: no DNS answer, no connection, a timeout, an HTTP 5xx, 404 or 410 from the API, or a page that isn't Odysee's JSON (a parked or replaced domain). Not offline, not 429 (busy), not a refused video.
- [x] Two checks, at least 6 hours apart, both failing: the first failure is remembered with its time; any later success forgets it. One failed check is still "Odysee isn't responding", as today, so a short outage never claims Odysee has shut down.
- [x] Then Troy shows one screen instead of Home (and in place of Search's results): "Odysee May Have Shut Down: Troy hasn't been able to reach Odysee since <date>. Troy is an unofficial app for Odysee and can't show or play anything without it. Your watch history and settings are kept, in case Odysee comes back." Try Again checks at once; it goes away by itself as soon as Odysee answers. Settings, About and Erase All Data stay reachable.
- [x] Watch history, hidden channels and Home's rows are kept, so nothing is lost if Odysee comes back.
- [x] No new connections: Troy still talks only to Odysee, so the privacy policy and manifest don't change. (No status file on GitHub or anywhere else.)
- [x] The remembered first failure is a stored key (`odyseeUnreachableSince`): in `storedKeys`, cleared by Erase All Data, and `StoredDataTests` covers it.
- [x] Tests: which errors count, the 6-hour rule, success clearing it, offline never counting; a UI test (`-TroySimulateOutage`: the first failure 7 hours ago, and every request now goes to an address that never resolves), plus the accessibility audit of the notice.

### 8. Sign-in, following, history sync (blocked on Odysee)

- Sign-in with Odysee's device flow: the TV shows a code and a QR code, you approve it on your phone or computer at `odysee.com/$/activate`. This is an OAuth 2.0 device grant on Odysee's Keycloak (`sso.odysee.com`, realm `Users`).
  **Blocked:** needs Troy's own client ID from Odysee (ask on Odysee's Discord). Odysee's own technical notes say each TV client should use its own ID.
- Following: a "Following" row with followed channels' newest videos, added to `HomeLayout`'s own rows so it can be moved and turned off like the others (turning off Featured and the categories then leaves Home showing only Following); Follow / Unfollow on channel pages. Follows live in Odysee's synced preferences; the read and write paths still need confirming with Odysee.
- Watch history: v1 keeps it on the device (milestone 4). Sync it with Odysee only if Odysee confirms a supported endpoint.
- Tokens live in the Keychain only. Odysee's internal API takes `auth_token` as a query or body parameter: send it in POST bodies where possible, and never log a URL or request that carries it. Refresh tokens before they expire; a refused refresh signs the viewer out cleanly.
- Account section in Settings: who is signed in, Sign Out. "Sign out and erase" removes the token, follows cache, history and resume points (choose, then confirm).
- Signed out, everything works as in 0.1.0.
- Privacy policy, About text and privacy manifest updated before release: Troy still collects nothing itself, but the account is Odysee's and the token is stored on the device.

### 9. Adaptive streaming (blocked on Odysee)

- Use a stream's HLS ladder (`master.m3u8`) for lower and adaptive quality, only if Odysee allows it and says how to find it without browser headers. Only for streams Troy is already allowed to play.

### 10. Before 1.0.0 ships

- Real icon and Top Shelf artwork; App Store name "Troy TV", home-screen name "Troy".
- Build with the current Xcode and tvOS SDK, and run the full test suite including the accessibility audit, on the simulator and a real Apple TV.
- Tests: resume rules (thresholds, bounded list, clear), device-flow parsing, token storage and sign-out erase.
- Accessibility pass on every new screen (VoiceOver labels, focus, Reduce Motion, contrast by eye).
- Real Apple TV checks: "Open Troy", "Open Troy TV", searching for "Troy TV".

### Later

- Channel banner.
- Mark or hide videos a creator only allows on odysee.com, if Odysee exposes a reliable signal before playback (today Troy shows "This video isn't available").

## Release order

- **0.2.0** (optional, ships without Odysee): milestones 3, 4 and 5.
- **0.2.1**: milestone 4's Record Watch History switch and Erase All Data, moving Home's rows by holding select, Home's rows on a Settings screen of their own, and closing the player when a video ends.
- **0.2.2**: a video Odysee's CDN refuses partway into the file (it served the start, then 401) says "This video isn't available" instead of "Something went wrong: unknown error".
- **0.2.3**: milestone 7 (a notice if Odysee shuts down).
- **0.3.0**: milestone 6 (Top Shelf extension).
- **1.0.0**: milestone 8 (sign-in and following), plus 9 if Odysee allows it, and 10. If Odysee never issues a client ID, 1.0.0 waits; nothing else in this plan does.

## Odysee rules that shape the code

From the Terms of Service (last updated February 2025) and Odysee's `llms.txt` developer notes, read 2026-12-04:

- Don't overburden the service (ToS §5a): debounce search, page lazily, no background polling beyond what Odysee's own clients do.
- Don't circumvent filtering or security (ToS §5i): only show what `claim_search` returns, hide `mature` content, never work around a refused stream (no spoofed Referer/Origin headers).
- Don't imply association with Odysee (ToS §6, §7).
- Internal `api.odysee.com` endpoints are described by Odysee as an internal contract that third parties should re-validate against current official clients before relying on them.
- Never log auth tokens.

## Users own their data

Troy keeps very little: hidden channels, watch history and resume points on the device, and once sign-in exists, a token in the Keychain. "Sign out and erase" removes all of it in two steps (choose, then confirm). Accounts themselves are Odysee's; account deletion and data export are done on odysee.com, and the app links there.
