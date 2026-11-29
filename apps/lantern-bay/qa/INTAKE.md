# INTAKE · Lantern Bay 0.4.2（Claude 接手，2026-11-29）

- 基线提交：`origin/main@d609a90`（Codex 直接推到 main，无 `codex/lantern-bay-web` 分支）。Claude 工作分支：`claude/lantern-bay-qa`。
- 引擎：Godot 4.4.1 / GDScript / Compatibility。**Claude 环境没有 Godot，且网络关闭无法下载** → Codex 的 6 组 610 项测试本轮全部 `not_run`，不采信 `qa/baseline-reports/` 作为本轮结论。

## 交接包清点

| 交接项 | 状态 | 位置 / 说明 |
|---|---|---|
| 新版策划书 | ✅ | `docs/GAME_DESIGN.md`（世界观较薄：只有“修海湾”一句，无故事/角色） |
| 数值表 | ✅ | `docs/ECONOMY.md` |
| 关卡表 | ✅ 部分 | `docs/LEVELS.csv/json`：有牌序/解/星，**缺“每关教什么、考什么、目标时长、目标胜率”** → P2 补件 |
| 原版对照表 | ⚠️ 缺 | 只有文字说明“TriPeaks NEUE 参照、8 局终分对照”，没有逐条“已做/改了/故意不同”表 → P2 补件 |
| 创新清单 | ⚠️ 缺 | 散在 GAME_DESIGN（港湾建设、教学），无“解决原版什么问题”逐条 → P2 补件 |
| 美术规格九节 | ⚠️ 部分 | `docs/ART_AUDIO.md` 有方向、配色、素材、动效；缺形状语言、角色、参考取舍九节结构 |
| 素材登记表 | ✅ 部分 | `ASSET_MANIFEST.json` 28 项，sha256 全部吻合；**每项缺“授权”字段**；生成记录在 `docs/provenance/` |
| 交付前自评四项 | ❌ 缺 | 没有手感矩阵、好玩打分、并排截图、≥10 秒动态 → P1（skill 3.1） |
| 可运行版本与启动方式 | ✅ | README（需本机 Godot 4.4.1） |
| Codex 测试与验收记录 | ✅ | `qa/tests/*.gd`、`docs/ACCEPTANCE.md`（在写完 Claude 用例后才读） |
| 原版拆解材料 | 无 | 留在 Codex 本地隔离目录 → 本轮**无法做原版代码/素材比对** |

## 基线

| 命令 | 结果 |
|---|---|
| `python3 tools/run_acceptance.py --godot …` | not_run：无 Godot 二进制 |
| `python3 -I qa/claude_tools/bay_sim.py --runs 300` | exit 0，PROBLEMS=[]，约 7 分钟 |
