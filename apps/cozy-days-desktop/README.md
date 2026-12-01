# Cozy Days desktop — Steam handoff

Status: local preview builds, not Steam release-ready. Based on `apps/cozy-days` in this repository; mobile/iOS source is not modified. `overlay/` holds desktop-specific files. `prepare.mjs` creates the ignored `game/` from the sibling game and overlays desktop changes. Windows and macOS are paid-up-front builds: no entry energy cost; tools are included; mobile shop and unsupported leaderboard/energy reward screens are hidden. The Windows build uses the icon resource postprocessor; it makes the executable unsigned, so any signing must occur afterwards.

## Build

Requires Node >=20, pnpm, Electron downloads, and desktop build prerequisites. From this directory:

```sh
pnpm install --frozen-lockfile
pnpm prepare:game
pnpm dist:win
pnpm dist:mac
```

`dist:win` produces `dist/win-unpacked/Cozy Days.exe` plus required files; run or upload the entire directory, not the exe alone. `dist:mac` produces `dist/mac/Cozy Days.app` (Intel) and `dist/mac-arm64/Cozy Days.app` (Apple silicon). Mac builds require a Mac. The bundle icon and runtime Dock icon both use the bundled Cozy Days artwork. The checked-in config does not include signing credentials. Use appropriate Apple Developer ID signing, hardened runtime and notarization when preparing a public Mac build. Windows executable resource editing occurs after packaging and before any signing.

## Verification and remaining work

- Local Mac Apple silicon build launched, opened a stage, and restored a save; user reported having verified a desktop build. Record the exact machines and repeat on final build.
- Source checks: 20 consecutive restarts without energy charge; stage 7 scan with empty tool inventory applied and saved state restored. `prepare:game` ran successfully on 2026-12-01.
- Windows and Intel Mac builds were produced but not independently launched by Codex on those OS/architectures. Test them before release. Windows EXE icon group was inspected after inserting six icon sizes; verify visually in Explorer.
- The application serves bundled files at 127.0.0.1:47322 to preserve a stable localStorage origin. Test port conflicts, save persistence, offline operation, resizing, input, complete and failed rounds, and all tool unlocks. No Steam Cloud or Steamworks integration is claimed.
- The desktop economy changes require full product QA, including loss recovery and reward text. The real-money store and energy reward-dependent activities are disabled in the desktop UI; compare against product decisions before release.
- `store/reference/` holds actual Mac window captures from an earlier desktop build for reference only. They contain window chrome, are not 16:9, and one contains an earlier navigation state. They are not final Steam screenshots. Capture final build gameplay at 1920×1080 or larger, 16:9, without window chrome; prepare actual required capsule images, trailer and localized copy. https://partner.steamgames.com/doc/store/assets
- No Steam app ID, price, Steam upload, Apple signing, notarization or launch approval has been configured by this handoff. Do not submit until actual final builds and store materials are checked.
- The repository is public. Do not commit credentials, private source research or generated signing files. Do not add generated `game/`, `node_modules/`, or `dist/`.

The `store/screenshots/` web-preview captures are also references: 1912×1080, not Steam-compliant. Retake in the final desktop build.
