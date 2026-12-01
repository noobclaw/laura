# SteamPipe upload kit (not run yet)

Fill in after the Steamworks app exists: `__APP_ID__`, `__WIN_DEPOT_ID__`, `__MAC_DEPOT_ID__`.

Layout expected by the templates (relative to this folder):

```
content/win/   <- contents of dist/win-unpacked (Cozy Days.exe at the root)
content/mac/   <- Cozy Days.app (notarized + stapled universal build, extracted with `ditto -x -k`)
```

Launch options to set in Steamworks › Installation › General:

| OS | Executable | Notes |
|---|---|---|
| Windows | `Cozy Days.exe` | 64-bit |
| macOS | `Cozy Days.app` | tick "64 Bit Binaries Included"; Apple silicon + Intel (universal) |

Rules:
- Upload only Developer ID signed **and notarized** macOS builds (Steam requirement). The CI "unsigned preview" zip is not uploadable.
- `SetLive` stays empty: uploading never changes the default branch. Setting a build live is done by hand after review.
- Use a dedicated Steam builder account with only "Edit App Metadata / Publish App Changes To Steam" for this app; its password and Steam Guard stay with the account owner.
- Extract the macOS zip with `ditto -x -k` (not Windows Explorer) so symlinks inside Electron frameworks and the code signature survive.
- Upload the macOS depot from a Mac (or the macOS CI runner with steamcmd), never from Windows: Windows cannot keep the
  executable bits and framework symlinks inside `Cozy Days.app`, and the app would fail to launch for Mac players.
