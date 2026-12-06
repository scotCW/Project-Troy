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

## Privacy

Troy has no server and no analytics. It talks directly to Odysee's public services.

## Contributing

Contributions are welcome, including ones written with AI coding assistants. See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Licence

Troy's code is released into the public domain under [the Unlicense](LICENSE). This covers Troy's own code only, not Odysee's name, services or content.

The "Troy" wordmark in the app icon is set in [Playfair Display](https://github.com/clauseggers/Playfair-Display) by Claus Eggers Sørensen, licensed under the SIL Open Font License 1.1. The font itself is not included in this repository.
