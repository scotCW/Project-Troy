# Contributing to Troy

Thanks for helping. Troy is a small, unofficial Apple TV app for Odysee, maintained in spare time, so replies to issues and pull requests may take a while.

## Before you start

- **Bugs and ideas:** open an issue first, using the templates. For anything bigger than a small fix, wait for a reply before writing much code, so nobody's work goes to waste.
- **Security problems:** report them privately, as [SECURITY.md](SECURITY.md) describes, not in an issue.
- **Problems with Odysee itself** (accounts, channels, videos missing everywhere) belong with Odysee. Troy can't fix them.
- [docs/v1-plan.md](docs/v1-plan.md) shows what is planned, done and blocked.

## Setup

You need Xcode 26 or later with the tvOS platform. There are no dependencies to install.

To run on a real Apple TV, put your Team ID in `Config/Local.xcconfig` (git ignores it), as the [README](README.md) explains. Never commit a Team ID, or anything else personal, to the project file.

## Making changes

[AGENTS.md](AGENTS.md) is the project's working notes: layout, commands, and the Odysee pitfalls that have already cost time. Read it before you change how Troy talks to Odysee. The rules that matter most:

- **No dependencies.** SwiftUI and Apple's frameworks only.
- **Respect Odysee's filtering.** List videos through `claim_search` with mature content excluded, and never work around a refused stream (no spoofed Referer or Origin headers). This follows Odysee's terms of service.
- **Branding.** Never use "Odysee" in Troy's name, icon or UI branding; "for Odysee" in a description is fine. Keep the unofficial notice.
- **Privacy.** Troy collects nothing and talks only to Odysee. A change that sends data anywhere else, or stores more on the device, also needs the privacy policy and the privacy manifest (`Troy/PrivacyInfo.xcprivacy`) updated, and should be discussed in an issue first.
- **Accessibility.** Every control needs a spoken label, focus must stay visible, and text must stay readable with Reduce Motion and Increase Contrast on.

Keep a pull request to one change. Match the style of the code around it.

## Testing

Run the unit tests before opening a pull request:

```bash
xcodebuild -project Troy.xcodeproj -scheme Troy -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' -only-testing:TroyTests test
```

If you changed a screen, also run the accessibility audit (`TroyUITests`, which needs the network), and check contrast by eye: the audit doesn't catch low contrast on tvOS. Try the change in the simulator with the remote too: focus, select, back.

## Pull requests

Say what changed, why, and how you tested it. For anything visible, add a screenshot.

By contributing, you agree to release your contribution into the public domain under the [Unlicense](LICENSE), like the rest of Troy.

## Working with AI coding assistants

LLM-assisted and agent-driven contributions are welcome: much of Troy itself was written that way. [AGENTS.md](AGENTS.md) exists for exactly this. Coding agents such as Claude Code, Codex, OpenCode and others pick it up automatically, and it keeps them away from mistakes already made once.

As with any contribution, test it for real: run the tests, and try the change on the simulator or an Apple TV. Don't submit code an assistant only says works.

If you find a pitfall an agent keeps falling into, a short note in AGENTS.md is a welcome contribution on its own.
