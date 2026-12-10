# PixelLift 1.2 — G8a audit and G8e acceptance

Independent audit (the auditor did not write this code), 2026-12-08/09, branch
`redesign/2026-12`. Scope: every 1.2 feature, the paywall, the store copy in
`store-aso/spec.json` (`com.noobclaw.photolift`), iOS / Android / languages /
errors / data / crashes. P0 = rejection, crash or dead end; P1 = user-visible;
P2 = polish or risk that could not be confirmed.

Release status, 2026-12-10: **English and Simplified Chinese G8e passed.**
The independent review verified the before/after and face-selection output.
Real-device checks remain before public release.

## 1. Purchase flow

- Every free gate opens `showProSheet` with a reason: 4x, 8x, PNG, HEIC, batch,
  daily limit, plus the home quota line and the "About Pro" links.
  `grep buyPro(` only hits `core/purchase.dart` and `tool/pro.dart`.
- Paywall: what Pro adds (4x; no daily limit; no tag; 8x / batch of 50 /
  PNG-HEIC; Photos edit + share sheet — the last two only on iOS), the store's
  localized price with a $6.99 fallback, Unlock, Restore purchases, privacy and
  terms. Unlock with no purchasable product shows a visible notice (checked on
  the simulator). Pro persists in `photolift.json` and is mirrored to the
  extensions through a shared keychain group.
- Free tier as the listing says: 3 photos a day at 2x with faces, colorize and
  all modes, corner tag. Checked end to end, including the tag being absent on
  Pro output.

## 2. iOS

- `NSPhotoLibraryAddUsageDescription` only (add-only save); the picker is
  `PHPickerViewController` (out of process), so no read key is needed. The key
  is localised in 8 languages for the app.
- **Fixed (P1): the share extension's own permission text was English only** —
  it saves to Photos itself, so its prompt showed English to every user.
  Added `PixelLiftShare/<8 languages>.lproj/InfoPlist.strings` and wired them
  into the extension's Resources phase (`ios/Runner.xcodeproj/project.pbxproj`).
  The acceptance run checks the strings are in the built `.appex`.
- **Fixed (P2): Photos editing extension could restore the small placeholder.**
  Photos hands the extension a screen-sized placeholder first; Restore was
  enabled before the full-size photo had loaded, so a quick tap saved a
  low-resolution edit, and a late full-size load replaced the restored preview
  with the original. Restore now waits for the full-size image
  (`PixelLiftShared/ExtensionRestore.swift`, `PixelLiftEdit/PhotoEditingViewController.swift`).
- `TARGETED_DEVICE_FAMILY = 1` on all three targets, portrait only, no
  `UIBackgroundModes`. Entitlements: keychain access group only (no App Group to
  register). Privacy manifests present for the app and both extensions.
- Shortcuts: `RestorePhotoIntent` (iOS 16+, deployment target 15 is guarded by
  `@available`) copies the file and hands it to Dart, which opens the restore
  setup. Daily quota and Pro rules apply as in the app.

## 3. Android

- `capabilities` on Android has no `packs` key, so `PackManager.supported` is
  false: modes, faces, colorize, 8x, PNG/HEIC, batch link and the two iOS-only
  paywall lines are all hidden. `takeIncoming` / `syncShared` / `detectFaces`
  fail soft. INTERNET stays removed (build-app "Verify shipped permissions").

## 4. Languages

- Every 1.2 string goes through `tr()` with all 8 languages
  (zh, en, zht, ja, es, pt, de, fr) — scripted check over `lib/`; the only
  partial ones are the app name (English fallback, by design) and the
  `~3 s` estimate shorthand. Extension UI strings have all 8 in Swift.
- Pack sizes now print in decimal MB (88.3 MB / 61.7 MB), matching the listing
  ("88 MB and 62 MB") and how iOS shows sizes; before, the app said 84.2 MB /
  58.9 MB next to a listing that said 88 / 62 (`lib/tool/packs.dart`).

## 5. Visible errors

- Pack download: network / checksum / storage each have their own message and
  a Retry; Cancel shows "Download cancelled". Runs: decode / memory / write /
  missing pack / busy each have a message and Retry. Single save: denied
  permission offers Settings.
- **Fixed (P1): batch "Save all" on a denied Photos permission** only said
  "Saved 0; 1 could not be saved" with no reason and no way out. It now says
  the permission was denied and offers Settings, and other failures carry
  their reason (`lib/tool/batch_screen.dart`).
- Silent catches left in the code are cleanup only (temp folders) — fine.

## 6. Data safety

- `photolift.json` is written atomically (tmp + rename, serialised); a corrupt
  file is set aside, not overwritten. Outputs are written to `.tmp` and renamed.
- 1.1 → 1.2: the new record fields (`mode`, `faces`, `colorized`) and the output
  format (from the file extension) default safely. **Verified on the
  simulator** with a data file in the exact 1.1 shape: history, quota, engine
  label all carried over.
- Packs: downloaded into `.staging`, every file SHA-256-checked against the
  bundled manifest, then renamed into place; leftovers are removed on the next
  launch. Network use is limited to that download (privacy text says so).

## 7. Crash / dead-end risks

- Double tap on Start: guarded (checked: one run, no "busy" dialog).
- Cancel during a run (button and back gesture): returns to setup, no history
  entry, no leftover files (checked). Cancel during download: stops at once,
  partial files removed (checked).
- Download sheet cannot be dismissed by drag; it closes exactly once.
- Dropped connection mid-download: the file resumes with a Range request
  (checked against a local server that cuts the first response in half).

## 8. Store copy vs implementation

| Claim (spec.json / paywall) | Status |
|---|---|
| AI upscaling 2x / 4x, 8x Pro, up to 24 MP | ✓ run on simulator (2x, 4x, 8x) |
| Face restoration, "Natural" default, slider stronger | ✓ runs at off / Natural / Strong, diff measured in face boxes, crops looked at |
| Tap a face in a group photo to skip it | ✓ run: skipped face untouched |
| Colorize black-and-white | ✓ run |
| Photo / Art / Document modes | ✓ runs |
| Three denoise levels | ✓ on screen; Document picks Strong |
| Keeps capture date and location | ✓ EXIF date + GPS in the output; switch off removes them. Placement in the Photos timeline (PHAsset `creationDate` / `location`) not verifiable without library read access |
| Shows print size at 300 dpi | ✓ row matches an independent computation; JPEG/PNG declare 300 dpi |
| Before/after slider with 100% loupe | ✓ on screen (screenshots) |
| JPEG; PNG and HEIC with Pro | ✓ runs, files opened |
| Batch up to 50 (Pro) | ✓ batch of 3 and Stop all run; picker limit 50 in code |
| Photos edit menu / share sheet (Pro), Shortcuts | embedded and registered (checked in the built bundle); **not run** — see below |
| Models downloaded once after asking, 88 MB / 62 MB, cancel any time, remove in Settings | ✓ all through the UI against the real host |
| Never uploaded, no account / ads / tracking | ✓ code: only network call is the pack GET |
| Runs on the Neural Engine | Core ML with all compute units; the simulator only has CPU, so speed is not verified |

## P0 found during acceptance: face restoration could ghost the whole photo

The batch "Stop all" result in two acceptance runs (and once in zh) came out
as a washed-out ghost of a face over the entire picture (screenshot
`home-end`). The bridge's new diagnostics showed why: on small or noisy faces
Vision returned landmarks that lay up to three face-box widths apart (eye
distance 1.6–3.0 × the box width, template footprint 8–21 × the box). The
similarity transform built from them mapped GFPGAN's 512-px template over
most of the image, and the blend pasted a stretched "face" across it.

Fixed in `ios/Runner/PacksEngine.swift`:
- landmarks are fitted inside Vision's face rectangles (two-stage detection);
- eyes are taken from the eye contours, not the single-point pupils;
- a detection whose landmarks leave its own face box (25 % slack), or whose
  template footprint is not 0.5–4 × the box, is skipped, never pasted;
- the bridge reports restored and skipped faces with their shape figures
  (`faceInfo`, `faceRejectedInfo`) — the app ignores them, the test logs them.

The acceptance test now checks that restoration stays on the faces (dress /
floor region unchanged against a faces-off run) and that the finished batch
photo is clean away from the faces.

## Fixed P2s found on the simulator screenshots

- Paywall showed both a back chevron and a close button; now one close
  button (`lib/tool/pro.dart`, `DsTopBar(close: true)`; the close button's
  tooltip now says Close, `lib/tool/ui/ds_widgets.dart`).
- Share of the full-resolution photo always declared `image/jpeg`, also for
  PNG / HEIC results (`lib/tool/result_screen.dart`).
- `ci_serve.sh` checked the local server after a fixed 2 s and failed a run
  when Python bound late; it now waits up to 30 s.

## Face restoration quality (coordinator question: does "Natural" do anything?)

Measured inside the detected face boxes of the GFPGAN test portrait (3 faces,
2x, against the same run with faces off): **Natural 7.1, Strong 13.5** mean
absolute RGB difference; over the whole frame Natural is only 0.13 because the
faces are a small part of the picture (that is why the earlier whole-frame
check read 0.10). Crops (screenshot `face-crops-off-natural-strong`): Strong
gives a clean face (glasses, moustache, eyes); Natural is a visible but modest
step from "off" — eyes and glasses a little sharper.

What the crops also show: on this heavily compressed, tiny-faced source the
**upscaler itself** (faces off) draws hard block seams and hair-like
colour texture on the woman's forehead and inside the man's glasses. Core ML
and ncnn produce the same thing (mean abs diff 0.5–0.6 on the faces; ncnn and
Core ML tile at different sizes, so it is not a tiling seam) — it is the
Real-ESRGAN model's response to the source's block artefacts, not a
conversion bug. At Natural (50 % blend) half of that texture stays on the
face; at Strong the face itself is clean but the forehead / hair outside the
GFPGAN template keeps it. Product suggestion (not changed here, it is a
design decision): default to about 0.7, or soften the upscaler's output on
face areas before blending.

## Remaining P2 (not fixed, why)

1. Privacy text (in-app and the web page) still says "does not request network
   access … does not use third-party services" and then, on iOS, describes the
   pack download from Alibaba Cloud. Not false on iOS (no network permission
   exists), but it reads as a contradiction. Needs a rewrite in 8 languages and
   on 256btc.com — left for the owner of the privacy page.
2. The Photos and share extensions pick their language from the system, not the
   in-app language setting (no shared preference). The Shortcuts action title
   and Siri phrases are English only (no `AppShortcuts.xcstrings`).
3. A photo arriving from Shortcuts while a restore is running pops the running
   setup page (`popUntil` ignores `PopScope`); the job finishes in the
   background and a new Start reports "previous photo is still processing".
4. No free-space check before a pack download; low storage is reported only
   after the download (or as a generic failure if Core ML cannot compile the
   pack on first use). No background task for the download: leaving the app
   pauses it, and it resumes (Range) on return — designed, not run.
5. Pre-existing, not 1.2: Settings entry is a "⋯" icon rather than a gear;
   zh display name is Chinese ("离线老照片修复", a deliberate decision in
   `branding.dart`) against the English-name rule.
6. Share extension output cap is 16 MP inside the extension memory limit; not
   measured on a device.
7. The face count on the setup page comes from Vision face rectangles, the
   restore from face landmarks on the upscaled image; a small face can be
   counted but not restored (group run: "5 of 6 faces" set, result
   "4 faces restored"). The result page tells the truth; the setup count can
   promise one more.
8. The setup preview is cropped to a 3:4..2:1 frame (`BoxFit.cover`), so on a
   tall portrait the face boxes of people near the top are cut off and hard to
   tap (seen with the test portrait).
9. "Unlock Pro" shows nothing until StoreKit answers (several seconds on the
   simulator): no progress indicator on the button.
10. Batch page keeps "Keep PixelLift open while it works" after Stop all.
11. Rating prompt calls the system review sheet directly after the third
    restore; iron rule 13 asks for the app's own "Do you like PixelLift?"
    card first (pre-existing, app-wide; left to the owner).

## What could not be verified on the simulator, and why

- **Photos editing extension and share extension**: a Flutter integration test
  cannot open the Photos app or the share sheet. The test checks they are
  embedded with the right extension points, their Core ML models and the
  localised permission text; running them needs a device (or an XCUITest).
- **Shortcuts action**: cannot be run from the test. The Dart side was driven
  with the same platform message the Swift intent sends; the Swift intent
  itself (file copy, cold-start `takeIncoming`) is untested.
- **Save to Photos / Save all**: the add-only permission alert cannot be
  answered from a Flutter test, so saving was not run; the date/location the
  saved asset gets is therefore unverified.
- **Purchase / restore**: StoreKit cannot complete a purchase on the CI
  simulator; Pro was switched on with `store.unlockPro()`. Extension Pro
  gating reads a keychain item that unsigned simulator builds cannot share.
- **App backgrounded mid-download / mid-run, low storage, Neural Engine speed**:
  not reproducible on the simulator.

## G8e acceptance runs

- [Run 166](https://github.com/noobclaw/laura/actions/runs/48457165849), English and Simplified Chinese: both runs failed four assertions on face restoration.
- [Run 179](https://github.com/noobclaw/laura/actions/runs/48497177773), English and Simplified Chinese: 177 checks passed and four failed per language after a Vision landmark recovery change. The JPEG portrait in the standard photo flow restored all three faces. The full-size PNG and the group photo restored zero. On the group photo the selected face showed zero pixel change. The release build must wait for a passing replacement run.
- [Landmark diagnostic run](https://github.com/noobclaw/laura/actions/runs/48508736743) reproduced the landmark failures without running the restoration model. Vision found six face rectangles in the group fixture, but several landmark results were far outside the image after sequential requests. Only two landmark fits passed. The [CPU-only diagnostic](https://github.com/noobclaw/laura/actions/runs/48512113899) still lost all landmarks on repeated inputs.
- The [Core Image fallback diagnostic](https://github.com/noobclaw/laura/actions/runs/48515814578) found all faces across the PNG and JPEG portraits (3 each), scaled JPEG portrait (3), and group JPEG (6), including repeated portrait and group requests. The release patch is [13d7ac3](https://github.com/noobclaw/laura/commit/13d7ac3cc51473d13fe5277fdd4f5734d617dffc). [Full English and Simplified Chinese acceptance](https://github.com/noobclaw/laura/actions/runs/48519365349) passed all 181 checks in each language. Full portrait: three faces restored, with a 0.00 dress/floor pixel difference. Group selection: five of six restored, with 0.00 difference in the skipped face and 8.40 in a selected face. Independent review checked the portrait and group output in both languages.
- [App Store metadata](https://github.com/noobclaw/laura/actions/runs/48497927967) and [screenshots](https://github.com/noobclaw/laura/actions/runs/48498944774) are staged in App Store Connect for 14 locales. There are five iPhone screenshots per locale.
- The [ten-language privacy policy](https://256btc.com/privacy/photolift/) is live and linked from App Store Connect. All six production model files match the app's manifest. On 2026-12-10 the Tokyo `noobclaw` bucket showed log shipping disabled and real-time access logging not enabled. The app sends download requests without user IDs and processes photos locally.
- [Signed iOS build 209](https://github.com/noobclaw/laura/actions/runs/48528152400) was selected for PixelLift 1.2.0. [App Store Connect](https://appstoreconnect.apple.com/apps/6811098971/distribution/reviewsubmissions/details/5ff22452-b2ea-413e-bebb-5f9c4b9f3743) confirmed Waiting for Review on 2026-12-10. Manual release is configured so the real-device checks can be performed before distribution.
