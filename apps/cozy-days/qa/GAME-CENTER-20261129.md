# Game Center integration — 2026-11-29

- Explicit user action signs in, submits total best stars (0–480) and opens Apple native leaderboard. Local progress works without sign-in. Web preview does not fabricate a leaderboard.
- Native bridge validates action, score and request IDs; navigation stays on the bundled loopback origin. Request timeout and stale-callback protection included.
- App Store Connect leaderboard created: `com.laura.cozydays.totalstars`, classic, integer 0–480, best score, descending. Resource ID `dfbf6d90-bb7c-4b17-8009-7b7ebf2bf794`. English metadata saved; other localizations in progress. Not submitted for App Review.
- Native entitlement configured; cloud compilation, archive, signing, IPA export and TestFlight upload succeeded in build 173 (workflow run 46211486767); physical account tests pending. Score range validation is not server-side anti-cheat.

Primary references checked 2026-11-29:
- https://developer.apple.com/help/app-store-connect/configure-game-center/manage-leaderboards/
- https://developer.apple.com/documentation/gamekit/authenticating-a-player
- https://docs.flutter.dev/platform-integration/platform-channels
