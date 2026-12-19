# Laura App 矩阵总账（全团队唯一真相源 Single Source of Truth）

> **多台电脑 / 多苹果 ID / 多平台协同规范（防撞车铁律）**
> 1. **唯一总表**：全团队工具 App 只认 `noobclaw/laura` 仓库 `main` 分支的本文件 `APP_MATRIX.md`（游戏请走 [`GAME_MATRIX.md`](GAME_MATRIX.md)，严禁混写）。其他打包仓（如 `laura_12_18`）不存副本，只放跳转指针。
> 2. **开工前先抢锁**：任意电脑上的 AI 开做 `[TODO]` 前，必须先 `git pull` 本文件：
>    - 核对「一、已做清单」与「二、待做清单」，严禁重复已占赛道；
>    - 将目标行状态改为 **`[IN_PROGRESS YYYY-MM-DD]`**，填齐 **认领机器 / 目标平台与账号 / 打包仓库 / 包名**，立即 `commit & push`；
>    - **Push 成功 = 抢锁成功**；冲突则重拉换下一个 `[TODO]`。
> 3. **双苹果 ID 强隔离红线（防 4.3 关联）**：
>    - `AppleID-1`（`noobclaw/laura_12_18`）使用包名前缀 `com.lauraco.*`；
>    - `AppleID-2`（独立打包仓）**必须使用完全独立的包名前缀、独立隐私页域名、独立 UI 骨架与图标风格**。
> 4. **平台与账号登记铁律（强制）**：每个 App **必须明确标记上架平台（App Store / Google Play / macOS 等）及对应的开发者账号代号**，提审与上线后同步回写。
> 5. **节点回写与调研共享**：提审改 `[IN_REVIEW]`，过审上线改 `[DONE / 已上线]` 并补齐 `ASC App ID` / `GP 包名`；新调研按独立文件名存入 [`research/`](research/README.md)（如 `research/round-05-YYYY-MM-DD-pc2.md`）。
>
> **最后更新**：2026-12-18

---

## 零、账号与平台字典（全团队统一代号）

| 账号代号 | 平台 | 开发者主体 / ID | 状态 | 对应打包仓 / 备注 |
|---|---|---|---|---|
| `AppleID-1` | Apple App Store (iOS/macOS) | `tao wen`（Team `5D7Q94WC2A`） | **主力在用** | 新项目 `noobclaw/laura_12_18`（`com.lauraco.*`）；历史 `#1`–`#10` 在 `noobclaw/laura` |
| `AppleID-2` | Apple App Store (iOS/macOS) | *(待填新苹果账号名 / Team ID)* | **第二账号** | 独立打包仓（包名前缀、隐私页域名、UI 骨架必须与 `AppleID-1` 彻底隔离） |
| `GP-个人` | Google Play | `WEN TAO`（`8183466970455209397`） | **⛔ 停用新上传** | 受 12 人×14 天封闭测试限制，严禁再传任何新 App |
| `GP-公司` | Google Play | *(待填公司主体名 / Org ID)* | **🔜 即将启用** | Organization 账号免 12 人测试；所有新 Android 包及 `#1`–`#10` 统一由此账号首发正式版 |

---

## 一、已做清单（DONE — 严禁重复开发）

### 1A. 新一代高客单双端工具 App（`#1`–`#10`，Apple 全部已上线 ✅）

| 编号 | 状态 | App 名称 | Bundle ID | 赛道 / 核心能力 | 定价 | Apple App Store（账号 / 状态 / ASC ID） | Google Play（账号 / 状态） | 源码仓库分支 |
|---|---|---|---|---|---:|---|---|---|
| `#1` | `[DONE]` | **PipeRule** | `com.laura.piperule` | 管道弯管下料：分数英寸偏移/马鞍、管件扣除、PDF 下料单 | `$14.99` | `AppleID-1` · **已上线** · `6846380476` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/piperule` |
| `#2` | `[DONE]` | **PoolDose** | `com.laura.pooldose` | 泳池水质化学：氯/pH/碱度/CYA/LSI 计算与加药日志 | `$14.99` | `AppleID-1` · **已上线** · `6846626291` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/pooldose` |
| `#3` | `[DONE]` | **KilnKeep** | `com.laura.kilnkeep` | 陶艺与釉料：胚体追踪、收缩/釉料缩放、SHA-256 照片备份 | `$19.99` | `AppleID-1` · **已上线** · `6846914262` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/kilnkeep` |
| `#4` | `[DONE]` | **FrameCut** | `com.laura.framecut` | 木工楼梯椽子：斜梁 IRC 校核、椽子鸟口、改版 Diff、PDF | `$19.99` | `AppleID-1` · **已上线** · `6847133609` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/framecut` |
| `#5` | `[DONE]` | **SpeedCut** | `com.laura.speedcut` | CNC 转速螺纹：铣/钻/车 RPM/IPM/马力、丝锥表与配方卡 | `$12.99` | `AppleID-1` · **已上线** · `6847138885` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/speedcut` |
| `#6` | `[DONE]` | **VoltRun** | `com.laura.voltrun` | 电工线管 NEC：偏移/马鞍、穿线率、310.16 载流量与压降 | `$14.99` | `AppleID-1` · **已上线** · `6847144690` | `GP-个人`（已建/封测中）→ **待换 `com.lauraco.*` 转 `GP-公司` 首发** | `laura@app/voltrun` |
| `#7` | `[DONE]` | **BendSheet** | `com.laura.bendsheet` | 钣金展开 DXF：1/16"↔mm 切换、反算 K 因子、分图层 DXF+PDF | `$19.99` | `AppleID-1` · **已上线** · `6847624042` | **未传 `GP-个人`** → 待 `GP-公司` 首发 | `laura@app/bendsheet` |
| `#8` | `[DONE]` | **QuiltCut** | `com.laura.quiltcut` | 拼布裁剪规划：混拼+中心布算料、WOF 条裁、余料重算、PDF | `$14.99` | `AppleID-1` · **已上线** · `6847626500` | **未传 `GP-个人`** → 待 `GP-公司` 首发 | `laura@app/quiltcut` |
| `#9` | `[DONE]` | **ReefLedger** | `com.laura.reefledger` | 海水珊瑚缸：零账号多缸同屏、硬件卡、批量防重、趋势图 | `$12.99` | `AppleID-1` · **已上线** · `6847629850` | **未传 `GP-个人`** → 待 `GP-公司` 首发 | `laura@app/reefledger` |
| `#10` | `[DONE]` | **DeckTakeoff** | `com.laura.decktakeoff` | 露台算量报价：面板/托梁/梁/立柱清单、改版 Diff、锁死 PDF | `$19.99` | `AppleID-1` · **已上线** · `6847633543` | **未传 `GP-个人`** → 待 `GP-公司` 首发 | `laura@app/decktakeoff` |

### 1B. 账号既有已上线工具 App（15 款，已占赛道不可重复）

| 编号 | 状态 | App 名称 | 赛道 / 主要能力 | 现定价 | Apple App Store（账号 / 状态） | Google Play（账号 / 状态） | 历史数据参考 |
|---|---|---|---|---:|---|---|---|
| `L01` | `[DONE]` | **PixelLift: AI Photo Upscaler** | AI 照片放大：本地 CoreML 超分与人像修复 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/photolift` 分支） | 23 笔 / `$170`（主力爆款） |
| `L02` | `[DONE]` | **AutoSnore: Snore Recorder** | 睡眠打鼾监测：离线打鼾录制与趋势统计 | `$7.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/autosnore` 分支） | 5 笔 / `$20.50` |
| `L03` | `[DONE]` | **Lathewise: CNC Lathe Calc** | CNC 车床加工：车削转速/进给/螺纹/锥度 | `$8.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/lathewise` 分支） | 3 笔 / 8 下载（**37.5% 转化**） |
| `L04` | `[DONE]` | **Rootpass: Pipe Fitter Calc** | 管道焊工/管工：切割展开、焊口坡口与角度 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/rootpass` 分支） | 1 笔 / 10 下载（**10% 转化**） |
| `L05` | `[DONE]` | **AstroPile: Astro Photo Stacker** | 深空天文摄影：多帧星空本地堆栈降噪 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/astropile` 分支） | 2 笔 / `$8.07` |
| `L06` | `[DONE]` | **Remcard: FSRS Flashcards** | 记忆闪卡学习：FSRS 间隔重复离线闪卡 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/remcard` 分支） | 1 笔 / `$5.44` |
| `L07` | `[DONE]` | **GoldenScout: Golden Hour** | 户外摄影工具：黄金/蓝调时刻太阳方位角 | `$3.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/goldenscout` 分支） | 35 下载 |
| `L08` | `[DONE]` | **PicWorks: Image Compressor** | 图片批量压缩：离线批量压缩与格式转换 | `$4.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/picbox` 分支） | 29 下载 |
| `L09` | `[DONE]` | **Orbit: Satellite Pass Tracker** | 卫星过境追踪：ISS 与人造卫星过境预报 | `$3.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/orbit` 分支） | 20 下载 |
| `L10` | `[DONE]` | **Accord: Perfume Formula Lab** | 调香配方实验：香精配比、稀释与配方库 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/accord` 分支） | 15 下载 |
| `L11` | `[DONE]` | **SiteStamp: GPS Geotag Camera** | 工程水印相机：GPS/时间/地址/项目水印 | `$6.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/fieldstamp` 分支） | 12 下载 |
| `L12` | `[DONE]` | **Daybird: Days Until Countdown** | 倒数日/纪念日：倒计时与小组件提醒 | `$1.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/daycount` 分支） | 10 下载 |
| `L13` | `[DONE]` | **Groovelens: Drum Sheet & Tabs** | 爵士鼓谱练习：鼓谱/节奏型与分轨节拍 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/groovelens` 分支） | 9 下载 |
| `L14` | `[DONE]` | **EchoJot: Offline Dictation** | 离线语音听写：端侧离线语音转文字 | `$4.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/echo-jot` 分支） | 7 下载 |
| `L15` | `[DONE]` | **Spindle: NAS Music Player** | NAS 音乐播放：直连家庭 NAS 离线播放 | `$9.99` | `AppleID-1` · **已上线** | `GP-个人`（有 `android-iap/spindle` 分支） | 6 下载 |

### 1C. 早期被拒 / 搁置工具 App（3 款 — 避坑记录）

| 编号 | 状态 | App 名称 | 赛道 | 曾提审平台 / 账号 | 备注 |
|---|---|---|---|---|---|
| `R01` | `[ARCHIVED / 被拒]` | **Draftbook: Novel Writing** | 小说写作 | `AppleID-1`（App Store 被拒）/ 未上 GP | 红海，暂不重做 |
| `R02` | `[ARCHIVED / 被拒]` | **Circuit Simulator: OhmBench** | 电路仿真 | `AppleID-1`（App Store 被拒）/ 未上 GP | 早期被拒 |
| `R03` | `[ARCHIVED / 被拒]` | **TuneBench: Tuner & Metronome** | 乐器调音器 | `AppleID-1`（App Store 被拒）/ 未上 GP | 免费红海 / 4.3(a) |

---

## 二、待做与认领清单（TODO / IN_PROGRESS — 第 4 轮调研结果）

> 详细调研证据见 [`research/round-04-2026-12-18-pc1.md`](research/round-04-2026-12-18-pc1.md)。
> **认领说明**：`PC-1` 已锁 `#11 DuctSpec`、`#12 VoicePure`；**其他电脑（如 `PC-2`）可直接认领 `#13`–`#18`**，填齐平台/账号/仓库/包名并 push 即可开工。

| 编号 | 优先级 | 状态 | 认领机器 | 目标 Apple 账号 | 目标 GP 账号 | 打包仓库 / 分支 | 包名 | 暂定名 | 赛道方向 | 买断价 | 总分 | 核心差异化切入点 |
|---|---|---|---|---|---|---|---|---|---|---:|---:|---|
| `#11` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `GP-公司` | `laura_12_18@app/ductspec` | `com.lauraco.ductspec` | **DuctSpec** | 蓝领：暖通空调（HVAC） | `$19.99` | **91** | 2025–2026 EPA R-454B/R-32（A2L）冷媒过热度/过冷度 + 等摩阻风管尺 + 静压/Delta-T 调试 PDF 工单。 |
| `#12` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `GP-公司` | `laura_12_18@app/voicepure` | `com.lauraco.voicepure` | **VoicePure** | 端侧 AI/媒体：人声降噪 | `$12.99` | **89** | 复制 `PixelLift` 公式；100% 端侧离线音视频去风噪/杂音 + 实时 A/B 试听 + 批量无损导出，降维打击周/年订阅竞品。 |
| `#13` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `GP-公司` | `laura_12_18@app/roofseam` | `com.lauraco.roofseam` | **RoofSeam** | 蓝领：屋面与金属屋顶 | `$19.99` | **86** | 多坡面算量 + 直立锁边金属板（Standing Seam）逐张下料清单 + 瓦片损耗与锁死报价 PDF（与 `#4 FrameCut` 区隔）。 |
| `#14` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `GP-公司` | `laura_12_18@app/blurvault` | `com.lauraco.blurvault` | **BlurVault** | 端侧 AI/隐私：批量打码 | `$9.99` | **85** | Apple Vision + ML Kit 全离线批量识别人脸/车牌/证件 + 多页 PDF 彻底涂黑 + 抹除 EXIF，半价对标 `Redactly`（`$24.99`）。 |
| `#15` | **P1** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `GP-公司` | `laura_12_18@app/rigvolt` | `com.lauraco.rigvolt` | **RigVolt** | 蓝领/户外：房车/船用离网电工 | `$14.99` | **84** | 12V–48V 往返回路 ABYC 线径与压降 + LiFePO4 低温降额电池组 + 保险丝匹配 + 接线 BOM PDF（与 `#6 VoltRun` 区隔）。 |
| `#16` | **P1** | `[TODO]` | `-` | `-` | `GP-公司` | `-` | `-` | **WeldBead** | 蓝领：焊工与金属加工 | `$14.99` | **83** | SMAW/GMAW/FCAW/GTAW 焊材重量、熔敷率、热输入、碳当量预热、保护气与工单成本 PDF（与 `#1 PipeRule` 区隔）。 |
| `#17` | **P1** | `[TODO]` | `-` | `-` | `GP-公司` | `-` | `-` | **HydraSpec** | 蓝领：重型机械/农机液压 | `$19.99` | **82** | 油缸推拉力/回程速度、泵马达排量/GPM/扭矩、软管内径流速压降、功率与散热排查单。 |
| `#18` | **P1** | `[TODO]` | `-` | `-` | `GP-公司` | `-` | `-` | **PlumbFlow** | 蓝领：商业/住宅水暖管道 | `$14.99` | **80** | IPC/UPC 给水/排水当量（WSFU/DFU）管径查表、排水坡度跌落、热水器恢复率、水泵扬程（TDH）PDF。 |

---

## 三、本轮淘汰 / 避坑红海清单（DO NOT BUILD）

| 淘汰方向 | 淘汰原因（实证） |
|---|---|
| **通用混凝土方量计算器（Concrete Slab Calc）** | App Store 头部 `Concrete Calculator Plus` 已有 **27,000+ 评分、4.8★ 且完全免费无广告**。 |
| **通用 PDF 扫描仪 / 泛文件管理 / 相册清理 / VPN / 万能遥控器** | 重度买量红海 + 高审核风险（4.2 / 4.3）。 |
| **通用单位换算 / 基础计算器 / 简单倒数日** | 极易触发 Apple 4.2（功能过简），且无付费溢价。 |
