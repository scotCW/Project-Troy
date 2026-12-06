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

### 2. Channels and video detail

- [x] Search finds channels as well as videos.
- [x] Channel page: avatar, name, videos (newest first), loading more while scrolling. A banner can come later.
- [x] Hold select on a video for "Go to <channel>".
- [x] About tab: version, unofficial notice, privacy and content summary.
- Resolution choice: blocked. See AGENTS.md; ask Odysee whether a third-party client may use a stream's `master.m3u8` (when its MP4 is allowed), or how to get the HLS redirect without a browser.
- Video detail screen before playback: title, channel, date, description, "Play", and a way to open the channel.
- Resume position stored on the device per video.

### 3. Sign-in, following, history

- Sign-in with Odysee's device flow: the TV shows a code, you approve it on your phone or computer at `odysee.com/$/activate`. This is an OAuth 2.0 device grant on Odysee's Keycloak (`sso.odysee.com`, realm `Users`).
  **Blocked:** needs Troy's own client ID from Odysee. Odysee's own technical notes say each TV client should use its own ID. Ask on Odysee's Discord (linked from the contribute page).
- Following: read followed channels and show a "Following" feed; follow/unfollow from channel pages. Follows live in Odysee's synced preferences; the exact read path for a non-wallet client still needs confirming.
- Watch history: Odysee records views server-side (`file/view`) and also lets clients keep history locally. v1 keeps history on the device; server sync later if the endpoints prove stable.
- Tokens live in the Keychain only. Odysee's internal API takes `auth_token` as a query or body parameter: send it in POST bodies where possible, and never log a URL or request that carries it.
- Sign out clears every token and all local data on the device.

### 4. App Store readiness

- Real icon and Top Shelf artwork; App Store name "Troy TV", home-screen name "Troy".
- Subtitle/description may say "for Odysee"; no Odysee name or logo in the icon, name or branding (Odysee ToS §6; trademark reg. 6771773). Ask Odysee in writing before using their name more prominently.
- [x] "Not affiliated with Odysee" notice in the app (About) and in the store description.
- Privacy policy hosted on the release account's site, linked from App Store Connect.
- [x] Privacy manifest (`PrivacyInfo.xcprivacy`): no tracking, no collected data, UserDefaults (CA92.1).
- TestFlight on a real Apple TV: "Open Troy", "Open Troy TV", App Store search for "Troy TV".
- Trademark and domain checks listed in the project bootstrap notes.
- [x] User-generated content (App Store guideline 1.2): Report (a QR code for Odysee's own report page) and Hide channel, in the card's long-press menu and the player's More (…) menu; hidden channels are kept on the device and restored from About.
- [ ] Submit 0.1.0 (1) to App Review.
- Some creators' streams are refused outside odysee.com (HTTP 401 for every video on, for example, Scott Manley's channel). Troy shows "This video isn't available"; consider marking or hiding these before playback if Odysee exposes a reliable signal.

## Odysee rules that shape the code

From the Terms of Service (last updated February 2025) and Odysee's `llms.txt` developer notes, read 2026-12-04:

- Don't overburden the service (ToS §5a): debounce search, page lazily, no background polling beyond what Odysee's own clients do.
- Don't circumvent filtering or security (ToS §5i): only show what `claim_search` returns, hide `mature` content, never work around a refused stream (no spoofed Referer/Origin headers).
- Don't imply association with Odysee (ToS §6, §7).
- Internal `api.odysee.com` endpoints are described by Odysee as an internal contract that third parties should re-validate against current official clients before relying on them.
- Never log auth tokens.

## Users own their data

Troy keeps very little: once sign-in exists, a token in the Keychain plus local history and resume points. "Sign out and erase" removes all of it in two steps (choose, then confirm). Accounts themselves are Odysee's; account deletion and data export are done on odysee.com, and the app links there.
