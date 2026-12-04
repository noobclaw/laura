# 收纳日子 · 抖音 / 微信小游戏版

The Douyin and WeChat mini-game editions of Cozy Days. Mini-game runtimes have no DOM, so the screens are drawn on a
canvas (`main.js`, `ui/`). Game rules, progress, rewards and stage data are the shared modules in `src/`, so
results match the web, iOS and TapTap versions.

## Build

```
node minigame/build.mjs douyin V1.0.0   # → dist/minigame-douyin/  open in 抖音开发者工具
node minigame/build.mjs wechat V1.0.0   # → dist/minigame-wechat/  open in 微信开发者工具
```

The build needs Python Pillow (`pip install pillow`, used for WebP recompression).

| Env var | Purpose |
|---|---|
| `MINIGAME_APPID` | appid written into `project.config.json`. WeChat defaults to `touristappid` (the dev tools' tourist mode). |
| `MINIGAME_REWARDED_UNIT` | Rewarded-video ad unit id. If it is empty, every "看视频" button is hidden and the game is still fully playable. |
| `MINIGAME_OUT` | Output folder. |
| `MINIGAME_IMAGES=png` | Palette PNG instead of WebP (total 10.5 MB instead of 8.8 MB). Only for a host found not to decode WebP on real phones. |

CI: `.github/workflows/build-cozy-minigame.yml` builds both packages on every push to `feature/cozy-douyin`, or on
demand with a version. Set the repository variables `DOUYIN_COZY_APPID`, `DOUYIN_COZY_REWARDED_UNIT`,
`WECHAT_COZY_APPID` and `WECHAT_COZY_REWARDED_UNIT` once the console has them.

## Package (V1.0.0 build)

| | Size | Limit |
|---|---|---|
| Main package: `game.js`, the home picture and the icon atlas | 2.1 MB | 4 MB |
| Subpackage `assets/`: 439 pictures (lossy WebP) and 16 stage packs | 6.7 MB | — |
| Total | 8.8 MB | 20 MB (the build fails above this) |

Two things keep the package small:

- **Stage data.** It goes from 63 MB to 2 MB. The per-stage outlines and hit grids are dropped because
  `applyAmericanArt` replaces them with the art manifest's own. The stages are stored as raw DEFLATE, ten per file, and
  decoded by `inflate.js`, so there is no third-party library. `test/minigame-data.test.js` checks that all 160 slim
  stages load the same payload as the full files.
- **Pictures.** They are recompressed as lossy WebP, the same way as the TapTap package.

## What differs from the TapTap edition

- **Language:** Simplified Chinese only, with no language setting. Douyin review does not accept Traditional Chinese
  or English text in the game. The logo reads 收纳日子.
- **No shop.** The TapTap "watch N videos for a pack" is left out because Douyin does not allow one reward to cost
  several ads. Each video gives one small reward, with the same daily caps as TapTap (`src/ad-rewards.js`):
  - energy: +1 per video, 5 a day
  - tool: +1 per video, 6 a day
- **Video buttons** carry a play mark (the platform asks for a video icon on rewarded buttons). A reward is granted
  only when `onClose` reports `isEnded`.
- **Douyin sidebar revisit (侧边栏复访):**
  - The home screen has a 侧边栏奖励 entry. Its dialog explains the steps and opens the sidebar
    (`tt.navigateToScene`).
  - A launch from the sidebar (scene 021036) can claim 1 energy + 1 hint once a day. This is placement `sidebar` in
    `src/ad-rewards.js`.
- **Capsule:** the top-row controls stay left of the host's capsule (`getMenuButtonBoundingClientRect`). The pause
  button sits inside the board, as in the TapTap edition.
- **Every dialog has a ✕.** There are no interstitial or banner ads, no autoplaying media and no debug text. Tapping
  the version line 5 times in Settings shows load timings, for phone self-tests.

## Checks

```
CANVAS_MODULES=… MINIGAME_REWARDED_UNIT=test MINIGAME_OUT=/tmp/mg node minigame/build.mjs douyin
node minigame/test/smoke.mjs /tmp/mg /tmp/shots   # boot, level 1 played by taps, every screen, screenshots
node minigame/test/flows.mjs /tmp/mg              # save across relaunch, no-Intl engine, energy video, video
                                                  # closed early, lost round, sidebar claim, small screen
```

These checks run against a fake `tt` host (`test/harness.mjs`, drawn with @napi-rs/canvas). They confirm that our
code is correct against the documented API. **They are not a phone test.** Still to check on real Douyin and
WeChat clients, both iOS and Android:

- WebP decoding
- Web Audio (`createWebAudioContext`)
- fonts
- frame rate on a low-end phone
- real ad fill
