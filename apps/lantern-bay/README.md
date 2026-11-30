# 灯湾接龙 · Lantern Bay

Godot **4.4.1** 游戏工程，版本 **0.4.3**，交付日期 **2026-11-29**。独立工程，不依赖仓库其他 App、Flutter 壳或原参照源码。当前可玩，不是商业上线完成版。

## 给 Claude Code 的入口

支付接入先读 [CLAUDE_IAP_HANDOFF.md](docs/CLAUDE_IAP_HANDOFF.md)，当前只提供入口，真实支付由 Claude 实现。

先读 [验收任务书](docs/CLAUDE_REVIEW.md)，按实际代码和构建验收，不直接把已有通过报告当作本轮结论。

| 材料 | 位置 |
| --- | --- |
| 当前游戏策划 | [GAME_DESIGN.md](docs/GAME_DESIGN.md) |
| 关卡说明与40局逐关表 | [LEVELS.md](docs/LEVELS.md)、[LEVELS.csv](docs/LEVELS.csv)、[LEVELS.json](docs/LEVELS.json) |
| 评分、建设和配置数值 | [ECONOMY.md](docs/ECONOMY.md) |
| 怎么收费、收费前缺什么 | [MONETIZATION.md](docs/MONETIZATION.md) |
| 内购接口、免费权益和语言边界 | [CLAUDE_HANDOFF.md](docs/CLAUDE_HANDOFF.md) |
| 美术、声音、字体与来源 | [ART_AUDIO.md](docs/ART_AUDIO.md)、[资产清单](docs/ASSET_MANIFEST.json) |
| 验收证据与未完成项 | [ACCEPTANCE.md](docs/ACCEPTANCE.md)、`qa/` |

## 运行

安装官方 Godot 4.4.1，编辑器打开此目录 `project.godot` 后运行。也可以在本目录执行：

```sh
godot --headless --editor --path . --import --quit
godot --path . -- --chapter-audit
```

第二条用隔离试玩存档，不覆盖普通玩家的 `voyage.json`。`godot` 可以替换为 Godot 4.4.1 可执行文件绝对路径。不要在运行相同验收脚本时开多个实例争写同一个隔离存档。

自动验收：

```sh
python3 tools/run_acceptance.py --godot /absolute/path/to/Godot --headless-only
python3 tools/run_acceptance.py --godot /absolute/path/to/Godot
```

第二条包含真实 GL 窗口渲染，需要图形会话；不是手机真机测试。所有脚本、数值夹具、解路径和报告都在此文件夹，无需原作 APK 或研究目录。本轮 R4 完整验收共17组1561项；包含原规则/关卡/存档/每日奖励回归，以及602项简洁版布局、真实指针入口和十语言检查。详见 `qa/CODEX-HANDOFF-20261130-r4.md`。

## 构建

安装匹配 Godot 4.4.1 的官方导出模板；Web 使用无线程模板。仅本地构建：

```sh
mkdir -p build/web
godot --headless --path . --export-release 'Local mobile browser' build/web/index.html
python3 tools/serve_preview.py --port 8766
```

打开 `http://127.0.0.1:8766/`。源码不包含引擎二进制、旧构建包或导出缓存。`qa/`、`docs/`、`tools/` 已从正式导出排除。不要把根仓库忽略的 `data/` 误排除；本 App 的 `.gitignore` 明确保留全部关卡 JSON。

## 当前边界

已做：40副固定新牌序、4种自由布局、7步操作教学、免费撤销/提示/重试、连消计分、音乐/音效/减少动效、本地保存、10种界面语言、四章共12项建设、每日牌局和签到收藏、永久免费贝壳/罗盘牌背、三档打赏展示与恢复购买入口。

未做：真实支付/验单/权益、广告、账号云存档、Android 包、实体手机验收、母语审校、真人留存及付费验证。iOS 签名包与 TestFlight 实际分发状态见 [IOS_TESTFLIGHT.md](docs/IOS_TESTFLIGHT.md)，不能把本地运行当成上传完成。花园仅效果预览，不可售卖。主玩法当前含明确参照差异，不能宣称完全复刻或已超越。

仓库公开不代表授予开源许可。原创部分遵循仓库根许可证；字体和 Godot 相关许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
