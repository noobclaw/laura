# Laura 游戏矩阵总账（游戏线唯一真相源 — 与工具 App 严格分开）

> **多台电脑 / 多会话 / 多平台游戏线协同规范（严禁写入工具线 `APP_MATRIX.md`）**
> 1. **文件严格分离（只管游戏）**：
>    - 游戏进度锁表：**本文件 `noobclaw/laura/GAME_MATRIX.md`**（绝不修改工具线的 `APP_MATRIX.md`）；
>    - 游戏调研归档：**`noobclaw/laura/research-games/`**（按独立文件名 `round-XX-YYYY-MM-DD-<pc>.md` 提交，零冲突）；
>    - 游戏统一经验 Skill：**`noobclaw/laura/skills/casual-game-factory/`**（所有游戏开发、手感、录屏、打包、上传、过审经验统一汇总回此 Skill 并推送）。
> 2. **打包仓库与工具共用（按苹果 ID 对应，用分支区分）**：
>    - 归属 `AppleID-1` 的游戏与工具共用 **`noobclaw/laura_12_18`**（12/12 CI Secrets 已配齐），**游戏一律使用 `game/<slug>` 分支**（工具用 `app/<slug>`）；
>    - 归属 `AppleID-2` 的游戏使用 ID-2 独立打包仓，**包名前缀、隐私页域名、美术/UI 风格必须与 `AppleID-1` 彻底隔离**。
> 3. **平台与账号登记铁律（强制）**：每款游戏**必须明确标记上架平台（App Store / Google Play / Steam / itch.io / 微信小游戏等）及对应的开发者账号代号**，提审与上线后同步回写。
> 4. **开工前先抢锁**：先 `git pull` 本文件 → 改为 `[IN_PROGRESS YYYY-MM-DD]` 并填齐 **认领机器 / 目标平台与账号 / 打包仓库 / 分支 / 包名** → **先 `push` 成功后再写代码**。
> 5. **提审与渠道红线**：游戏苹果首审必带操作录屏 + 满配 2.1 备注；Google Play **严禁再往 `GP-个人` 上传新游戏**，统一留待 `GP-公司` 首发正式版。
>
> **最后更新**：2026-12-18

---

## 零、账号与平台字典（全团队统一代号）

| 账号代号 | 平台 | 开发者主体 / ID | 状态 | 对应打包仓 / 备注 |
|---|---|---|---|---|
| `AppleID-1` | Apple App Store (iOS/macOS) | `tao wen`（Team `5D7Q94WC2A`） | **主力在用** | 共用 `noobclaw/laura_12_18`（游戏走 `game/<slug>` 分支） |
| `AppleID-2` | Apple App Store (iOS/macOS) | *(待填新苹果账号名 / Team ID)* | **第二账号** | 独立打包仓（包名/隐私页/美术风格与 `AppleID-1` 强隔离） |
| `GP-个人` | Google Play | `WEN TAO`（`8183466970455209397`） | **⛔ 停用新上传** | 受 12 人×14 天封闭测试限制，严禁再传任何新游戏 |
| `GP-公司` | Google Play | *(待填公司主体名 / Org ID)* | **🔜 即将启用** | Organization 账号免 12 人测试，所有新 Android 游戏统一首发此账号 |
| `Steam / itch / 微信` | 其他游戏平台（按需） | *(按实际账号填)* | **可选扩展** | 若同步上架 PC/Web/小游戏，在「其他平台」列显式标明账号与状态 |

---

## 一、已做 / 已有游戏清单（DONE / IN_REVIEW / DRAFT — 严禁重复开发）

| 编号 | 状态 | 游戏名称 | 赛道 / 玩法 | Apple App Store（账号 / 状态） | Google Play（账号 / 状态） | 其他平台（账号 / 状态） | 打包仓库 / 分支 | 内购区间 |
|---|---|---|---|---|---|---|---|---|
| `G01` | `[DONE]` | **Souq Tycoon** | 阿拉伯市集放置模拟经营 | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/souq` 分支） | 无 | 历史仓 | `$0.99–$99.99` |
| `G02` | `[DONE]` | **Shiba & Lantern Garden** | 柴犬灯笼庭院解谜 | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/lantern` 分支） | 无 | 历史仓 | `$0.99–$99.99` |
| `G03` | `[DONE]` | **Spin Mower: Blade Clash** | 割草肉鸽动作 | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/spin-mower` 分支） | 无 | 历史仓 | `$0.99–$99.99` |
| `G04` | `[DONE]` | **Lantern Bay: Solitaire** | 治愈灯塔纸牌接龙 | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/lantern-bay` 分支） | 无 | 历史仓 | `$0.99–$4.99` |
| `G05` | `[IN_REVIEW]` | **1/80: Life Simulator** | 人生模拟策略 | `AppleID-1` · **审核中** | 未上 GP | 无 | 历史仓 | `$1.99–$4.99` |
| `G06` | `[IN_REVIEW]` | **Cozy Days: Sort & Tidy Up** | 治愈收纳消除 | `AppleID-1` · **审核中** | 未上 GP | 无 | 历史仓 | `$0.99–$4.99` |
| `G07` | `[DRAFT]` | **涂鸦鸦躲猫猫** | 涂鸦卡通躲猫猫 | `AppleID-1` · **草稿** | 未上 GP | 无 | 历史仓 | `-` |
| `G08` | `[DRAFT]` | **MeadowHex: Cozy Village** | 六边形建村拼图 | `AppleID-1` · **草稿** | 未上 GP | 无 | 历史仓 | `-` |

---

## 二、待做与开发中游戏清单（TODO / IN_PROGRESS — 由游戏会话认领与追加）

> 新游戏统一从 `G09` 起顺延编号；详细调研证据放入 [`research-games/`](research-games/README.md) 并在本表附链接。

| 编号 | 优先级 | 状态 | 认领机器/会话 | Apple App Store（账号 / 状态 / ASC ID） | Google Play（账号 / 状态） | 其他平台（账号 / 状态） | 打包仓库 / 分支 (`game/<slug>`) | 包名 | 暂定游戏名 | 赛道 / 核心玩法 | 变现模式 | 调研报告 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `G09` | `P0` | `[TODO]` | `-` | `-` | `GP-公司` | 无 | `-` | `-` | *(待游戏会话填入)* | - | - | - |

---

## 三、已淘汰 / 避坑游戏赛道清单（DO NOT BUILD）

| 淘汰方向 | 淘汰原因 |
|---|---|
| *(由游戏会话调研后持续补充)* | - |
