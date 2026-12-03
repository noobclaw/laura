# 灯湾接龙 · TapTap H5 小游戏版（2026-12）

个人开发者没有版号，不能内购，所以 TapTap 版走「H5 小游戏 + 小游戏备案 + TapTap 激励视频」。流程同 Cozy Days，见 codex-handoff-test skill「九之一」。

## 和其他版本的差别

| 项 | TapTap 版 | 其他（Mac / 本地 Web / iOS） |
| --- | --- | --- |
| 商店入口 | 隐藏（港湾底部只剩航线、外观；外观页只剩回到灯湾） | 保留预留入口 |
| 存档 | Godot `user://voyage.json` + 每次保存镜像到 `tap.setStorageSync('lanternbay-voyage')`；文件丢了从 tap 存储恢复 | 只有 `user://` |
| 激励视频 | 失败面板「看视频，再拿5张牌」 | 无 |

开关：`tools/build_taptap.py` 在 `index.html` 注入 `window.lanternTap`（`tools/taptap/lantern-tap.js`），`code/taptap_bridge.gd` 用 JavaScriptBridge 检测它；没有就全部不生效。

## 激励视频规则

- 只在失败（抽牌堆空且无可接牌）时出现，不打断进行中的一局，教学中不出现。
- 看完整（`onClose` 的 `isEnded`）才发：把已经打出的牌（不含当前底牌）最多 5 张放回抽牌堆，能接上明牌的优先。52 张牌集合不变，存档校验照常通过。之后从这里继续，之前的步骤不能再撤销。
- 每局最多 2 次，每天最多 6 次（`TapBridge.ROUND_ADS / DAILY_ADS`）。中途关闭不发，提示「视频没看完」。
- 广告位 ID 为空时按钮不出现，可以先过审。拿到 ID 后设仓库变量 `LANTERN_BAY_TAPTAP_PORTRAIT_UNIT`（竖屏激励视频），重跑 CI 出新版本。

## 出包与验证

- CI：`.github/workflows/build-lantern-bay-taptap.yml`。重生成子集字体（新文案要字形）→ 无头测试 + `qa/tests/validate_taptap.gd` → 用假 `tap` 在 Chrome 跑 `qa/claude_tools/taptap_smoke.mjs`（从 tap 存储恢复一局失败 → 点视频 → 5 张回到抽牌堆并存回）→ 出包。
- 产物 `lantern-bay-taptap-h5-<版本>`：解压是 `lantern-bay/index.html`，直接在 TapTap 后台「上传包体」选 H5 包。
- 本地：`python3 tools/build_taptap.py --godot <Godot 4.4.1>`，产物在 `build/taptap/` 和 `dist/`。
- 大小：约 62 MB 解压 / 26 MB 压缩，其中引擎 `index.wasm` 44 MB（官方无线程模板）。启动页有百分比进度，下载完显示「正在启动…」。
