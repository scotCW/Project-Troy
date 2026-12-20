# Troy TV

An unofficial Apple TV app for watching videos from [Odysee](https://odysee.com).

> Troy is an independent, third-party project. It is not made, endorsed or supported by Odysee Inc. "Odysee" is a trademark of Odysee Inc.

## Status

Early development. The MVP browses Odysee's curated home rows, searches, and plays videos. Sign-in, following and history are planned; see [docs/v1-plan.md](docs/v1-plan.md).

## Requirements

- Xcode 26 or later with the tvOS platform installed (Xcode → Settings → Components)
- An Apple TV or the tvOS Simulator running tvOS 17 or later

No package managers or other tools are needed.

## Build and run

Open `Troy.xcodeproj`, pick the **Troy** scheme and an Apple TV simulator, and press Run.

From the command line:

```bash
xcodebuild -project Troy.xcodeproj -scheme Troy -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' test
```

To run on a real Apple TV, create `Config/Local.xcconfig` (git ignores it) with your Team ID:

```
DEVELOPMENT_TEAM = YOURTEAMID
```

Change the bundle identifier too if `app.Troy-TV` is not yours. Choosing a team in Xcode's *Signing & Capabilities* also works, but it writes your Team ID into the project file.

## If Odysee shuts down

Troy is only a window onto Odysee: it has no server or catalogue of its own, so without Odysee it can't show or play anything. Odysee hasn't answered developer questions ([odysee-frontend#3589](https://github.com/OdyseeTeam/odysee-frontend/issues/3589)), and its public repositories have been quiet since October 2026. If the service stops, viewers should be told plainly, not left with "Odysee isn't responding" on every screen and no idea whether it will ever come back.

So Troy watches the requests it already makes:

- A failure only counts when the Apple TV itself is online and Odysee can't be found or reached, its servers fail, or something else answers at its address. Being offline, Odysee being busy, or a refused video never counts.
- One failure is treated as an outage, as before. Only a second failure at least 6 hours later, with no answer from Odysee in between, shows "Odysee May Have Shut Down" in place of Home and Search's results.
- Any answer from Odysee clears it at once. Watch history and settings are kept, in case Odysee comes back, and Erase All Data forgets the first failure.
- It adds no connections: Troy still talks only to Odysee, and checks no status page elsewhere.

## Privacy

Troy has no server and no analytics. It talks directly to Odysee's public services.

## Contributing

Contributions are welcome, including ones written with AI coding assistants. See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Licence

Troy's code is released into the public domain under [the Unlicense](LICENSE). This covers Troy's own code only, not Odysee's name, services or content.

The "Troy" wordmark in the app icon is set in [Playfair Display](https://github.com/clauseggers/Playfair-Display) by Claus Eggers Sørensen, licensed under the SIL Open Font License 1.1. The font itself is not included in this repository.
