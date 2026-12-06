# Security Policy

## Supported versions

Only the latest release on the App Store, and the `master` branch, get security fixes.

## Reporting a vulnerability

Please report security problems privately, not in a public issue:

1. Open the repository's [Security tab](https://github.com/scotCW/Project-Troy/security).
2. Choose **Report a vulnerability**.

Include what you found, how to reproduce it, and which version of Troy (About shows it) and tvOS you used.

You should get a reply within a week. Fixes ship in the next App Store update, and the report is credited in the advisory unless you'd rather not be named.

## What is in scope

Troy has no server and no accounts of its own, so the useful reports are about the app itself, for example:

- Troy sending data anywhere other than Odysee, or anything its privacy policy doesn't describe
- Troy mishandling content from Odysee's API in a way that could harm the viewer
- Hidden channels, or later sign-in tokens, being stored or exposed insecurely

## Out of scope

- Odysee's own website, API, servers or accounts. Troy is unofficial and can't fix these; report them to Odysee.
- Videos and channels themselves. To report content, hold select on a video in Troy and choose Report Video, or use Odysee's report page.
