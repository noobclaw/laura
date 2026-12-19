# Laura App 矩阵总账（全团队唯一真相源 Single Source of Truth）

> **多台电脑 / 多苹果 ID / 多打包仓协同规范（防撞车铁律）**
> 1. **唯一总表**：全团队只认 `noobclaw/laura` 仓库 `main` 分支的本文件 `APP_MATRIX.md`。其他打包仓（如 `laura_12_18`、`laura_id2`）一律不存副本，只放跳转指针。
> 2. **开工前先抢锁**：任意电脑上的 AI 准备开做某个 `[TODO]` 项目前，必须先 `git pull` 本文件：
>    - 核对 **「一、已做清单」** 与 **「二、待做清单」**，严禁重复已做或已认领赛道；
>    - 将目标行状态改为 **`[IN_PROGRESS]`**，填齐 **认领机器 / 苹果ID / 打包仓库 / 包名**，立即 `commit & push`；
>    - **Push 成功 = 抢锁成功**；若遇 `non-fast-forward` 冲突，重拉后改抢下一个 `[TODO]`。
> 3. **双苹果 ID 强隔离红线（防 4.3 关联）**：
>    - `AppleID-1`（`noobclaw/laura_12_18`）使用包名前缀 `com.lauraco.*`；
>    - `AppleID-2`（独立打包仓）**必须使用完全独立的包名前缀、独立隐私页域名、独立 UI 骨架与图标风格**，严禁跨账号复刻。
> 4. **节点回写与调研共享**：
>    - 提审改 `[IN_REVIEW]`，过审上线改 `[DONE / 已上线]` 并补齐 `ASC App ID` 与仓库分支；
>    - 任一电脑完成新调研，先将完整调研报告按独立文件名存入 [`research/`](research/README.md)（如 `research/round-05-YYYY-MM-DD-pc2.md`，零冲突），再把入选 P0/P1 顺延编号（`#19`、`#20`…）登记到本文件，全员共享。
> 5. **Google Play 红线**：严禁再向个人开发者账号上传新 App，所有 Android 包统一留待**公司开发者账号**直发正式版。
>
> **最后更新**：2026-12-18

---

## 一、已做清单（DONE — 严禁重复开发）

### 1A. 新一代高客单双端工具 App（`#1`–`#10`，全部已上线 Apple App Store ✅）

| 编号 | 状态 | App 名称 | Bundle ID | 苹果ID | 赛道 / 关键词 | 核心能力 | 定价 (USD) | ASC App ID | 仓库分支 | Android 状态 |
|---|---|---|---|---|---|---|---|---|---|---|
| `#1` | `[DONE / 已上线]` | **PipeRule** | `com.laura.piperule` | `AppleID-1` | 管道弯管下料 | 分数英寸偏移/马鞍弯管、管件扣除与 PDF 下料单 | `$14.99` | `6846380476` | `laura@app/piperule` | 待公司号重构包名重发 |
| `#2` | `[DONE / 已上线]` | **PoolDose** | `com.laura.pooldose` | `AppleID-1` | 泳池水质化学 | 氯/pH/碱度/CYA/LSI 配比计算与加药日志 | `$14.99` | `6846626291` | `laura@app/pooldose` | 待公司号重构包名重发 |
| `#3` | `[DONE / 已上线]` | **KilnKeep** | `com.laura.kilnkeep` | `AppleID-1` | 陶艺与釉料 | 胚体追踪、泥料收缩/釉料缩放与 SHA-256 ZIP 照片备份 | `$19.99` | `6846914262` | `laura@app/kilnkeep` | 待公司号重构包名重发 |
| `#4` | `[DONE / 已上线]` | **FrameCut** | `com.laura.framecut` | `AppleID-1` | 木工楼梯椽子 | 楼梯斜梁 IRC 校核、椽子鸟口切口、改版 Diff 与 PDF | `$19.99` | `6847133609` | `laura@app/framecut` | 待公司号重构包名重发 |
| `#5` | `[DONE / 已上线]` | **SpeedCut** | `com.laura.speedcut` | `AppleID-1` | CNC 转速螺纹 | 铣/钻/车 RPM/IPM/马力、UN/公制/NPT 丝锥表与配方卡 | `$12.99` | `6847138885` | `laura@app/speedcut` | 待公司号重构包名重发 |
| `#6` | `[DONE / 已上线]` | **VoltRun** | `com.laura.voltrun` | `AppleID-1` | 电工线管 NEC | 偏移/马鞍弯管、穿线率、310.16 载流量与压降零广告工单 | `$14.99` | `6847144690` | `laura@app/voltrun` | 待公司号重构包名重发 |
| `#7` | `[DONE / 已上线]` | **BendSheet** | `com.laura.bendsheet` | `AppleID-1` | 钣金展开 DXF | 1/16"↔mm 无损切换、实测反算 K 因子、分图层 DXF+PDF | `$19.99` | `6847624042` | `laura@app/bendsheet` | 待公司号首提正式版 |
| `#8` | `[DONE / 已上线]` | **QuiltCut** | `com.laura.quiltcut` | `AppleID-1` | 拼布裁剪规划 | 混拼+中心图案布算料、WOF 条裁、裁错余料重算与 PDF | `$14.99` | `6847626500` | `laura@app/quiltcut` | 待公司号首提正式版 |
| `#9` | `[DONE / 已上线]` | **ReefLedger** | `com.laura.reefledger` | `AppleID-1` | 海水珊瑚缸 | 零账号多缸同屏、硬件卡片、批量防重录入、趋势图与备份 | `$12.99` | `6847629850` | `laura@app/reefledger` | 待公司号首提正式版 |
| `#10` | `[DONE / 已上线]` | **DeckTakeoff** | `com.laura.decktakeoff` | `AppleID-1` | 露台算量报价 | 面板/托梁/2x10 梁/立柱全清单、本地单价、改版 Diff 与 PDF | `$19.99` | `6847633543` | `laura@app/decktakeoff` | 待公司号首提正式版 |

### 1B. 账号既有已上线工具 App（15 款，已占赛道不可重复）

| 编号 | 状态 | App 名称 | 赛道 | 主要能力 | 现定价 (USD) | 历史数据参考 |
|---|---|---|---|---|---|---|
| `L01` | `[DONE / 已上线]` | **PixelLift: AI Photo Upscaler** | AI 照片放大 | 本地 CoreML AI 图像超分无损放大与人像修复 | `$9.99` | 23 笔 / `$170`（主力爆款） |
| `L02` | `[DONE / 已上线]` | **AutoSnore: Snore Recorder** | 睡眠打鼾监测 | 离线夜间打鼾自动录制与鼾声强度趋势统计 | `$7.99` | 5 笔 / `$20.50` |
| `L03` | `[DONE / 已上线]` | **Lathewise: CNC Lathe Calc** | CNC 车床加工 | 车削转速/进给、螺纹/锥度参数计算 | `$8.99` | 3 笔 / 8 下载（**37.5% 转化**） |
| `L04` | `[DONE / 已上线]` | **Rootpass: Pipe Fitter Calc** | 管道焊工/管工 | 管道切割展开、焊口坡口与管件角度计算 | `$9.99` | 1 笔 / 10 下载（**10% 转化**） |
| `L05` | `[DONE / 已上线]` | **AstroPile: Astro Photo Stacker** | 深空天文摄影 | 多帧星空/星云照片本地堆栈降噪增强 | `$9.99` | 2 笔 / `$8.07` |
| `L06` | `[DONE / 已上线]` | **Remcard: FSRS Flashcards** | 记忆闪卡学习 | FSRS 间隔重复算法离线闪卡（对标 Anki） | `$9.99` | 1 笔 / `$5.44` |
| `L07` | `[DONE / 已上线]` | **GoldenScout: Golden Hour** | 户外摄影工具 | 黄金/蓝调时刻太阳方位角与拍摄窗口预测 | `$3.99` | 35 下载 |
| `L08` | `[DONE / 已上线]` | **PicWorks: Image Compressor** | 图片批量压缩 | 本地离线批量压缩、改尺寸与格式转换 | `$4.99` | 29 下载 |
| `L09` | `[DONE / 已上线]` | **Orbit: Satellite Pass Tracker** | 卫星过境追踪 | ISS 空间站与人造卫星过境预报及观测提醒 | `$3.99` | 20 下载 |
| `L10` | `[DONE / 已上线]` | **Accord: Perfume Formula Lab** | 调香配方实验 | 香精原料配比、稀释度换算与配方库管理 | `$9.99` | 15 下载 |
| `L11` | `[DONE / 已上线]` | **SiteStamp: GPS Geotag Camera** | 工程水印相机 | 自动加盖 GPS 经纬度/时间/地址/项目信息 | `$6.99` | 12 下载 |
| `L12` | `[DONE / 已上线]` | **Daybird: Days Until Countdown** | 倒数日/纪念日 | 日程倒计时与桌面小组件提醒 | `$1.99` | 10 下载 |
| `L13` | `[DONE / 已上线]` | **Groovelens: Drum Sheet & Tabs** | 爵士鼓谱练习 | 鼓谱/节奏型识谱与分轨节拍辅助 | `$9.99` | 9 下载 |
| `L14` | `[DONE / 已上线]` | **EchoJot: Offline Dictation** | 离线语音听写 | 端侧离线语音转文字与笔记整理 | `$4.99` | 7 下载 |
| `L15` | `[DONE / 已上线]` | **Spindle: NAS Music Player** | NAS 音乐播放 | 直连家庭 NAS/私有音频库的离线播放器 | `$9.99` | 6 下载 |

### 1C. 早期被拒 / 搁置工具 App（3 款 — 避坑记录）

| 编号 | 状态 | App 名称 | 赛道 | 备注 |
|---|---|---|---|---|
| `R01` | `[ARCHIVED / 被拒]` | **Draftbook: Novel Writing** | 小说写作 | 早期被拒，红海，暂不重做 |
| `R02` | `[ARCHIVED / 被拒]` | **Circuit Simulator: OhmBench** | 电路仿真 | 早期被拒 |
| `R03` | `[ARCHIVED / 被拒]` | **TuneBench: Tuner & Metronome** | 乐器调音器 | 早期被拒，免费红海 |

### 1D. 游戏类 App（8 款 — 独立分组，避免重复）

| 编号 | 状态 | 游戏名称 | 赛道 / 玩法 |
|---|---|---|---|
| `G01` | `[DONE / 已上线]` | **Souq Tycoon** | 阿拉伯市集放置模拟经营 |
| `G02` | `[DONE / 已上线]` | **Shiba & Lantern Garden** | 柴犬灯笼庭院解谜 |
| `G03` | `[DONE / 已上线]` | **Spin Mower: Blade Clash** | 割草肉鸽动作 |
| `G04` | `[DONE / 已上线]` | **Lantern Bay: Solitaire** | 治愈灯塔纸牌接龙 |
| `G05` | `[IN_REVIEW / 审核中]` | **1/80: Life Simulator** | 人生模拟策略 |
| `G06` | `[IN_REVIEW / 审核中]` | **Cozy Days: Sort & Tidy Up** | 治愈收纳消除 |
| `G07` | `[DRAFT / 草稿]` | **涂鸦鸦躲猫猫** | 涂鸦卡通躲猫猫 |
| `G08` | `[DRAFT / 草稿]` | **MeadowHex: Cozy Village** | 六边形建村拼图 |

---

## 二、待做与认领清单（TODO / IN_PROGRESS — 第 4 轮调研结果）

> 评分标准按 `utility-app-production` Skill：痛点强度 25% + 竞品缺口 25% + 付费意愿 25% + 独立毛利 15% + 过审安全 10%（满分 100 分）。
> **认领说明**：`PC-1` 已先锁定 `#11 DuctSpec` 与 `#12 VoicePure`；**其他电脑（如 `PC-2`）可直接认领 `#13 RoofSeam`、`#14 BlurVault` 或 `#15`–`#18`**，改状态并 push 即可并行开干！

| 编号 | 优先级 | 状态 | 认领机器 | 苹果ID | 打包仓库 | 包名 | 暂定名 | 赛道方向 | 目标买断价 | 总分 | 核心差异化切入点 |
|---|---|---|---|---|---|---|---|---|---:|---:|---|
| `#11` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `noobclaw/laura_12_18` | `com.lauraco.ductspec` | **DuctSpec** | 蓝领：暖通空调（HVAC） | `$19.99` | **91** | **2025–2026 美区 EPA 强制换代 R-454B / R-32（A2L）冷媒**；全离线过热度/过冷度 + 等摩阻风管尺（圆/方管互转）+ 静压/Delta-T 调试 PDF 工单。 |
| `#12` | **P0** | `[IN_PROGRESS 2026-12-18]` | `PC-1` | `AppleID-1` | `noobclaw/laura_12_18` | `com.lauraco.voicepure` | **VoicePure** | 端侧 AI/媒体：人声降噪 | `$12.99` | **89** | **复制 `PixelLift` 爆款公式**；100% 端侧离线音视频去风噪/电流声/环境杂音 + 实时 A/B 试听 + 批量无损导出，降维打击 `$5.99/周` / `$44.99/年` 云端订阅竞品。 |
| `#13` | **P0** | `[TODO]` | `-` | `-` | `-` | `-` | **RoofSeam** | 蓝领：屋面与金属屋顶 | `$19.99` | **86** | 直击 Roofr/Hover `$49–$300/月` 订阅；多坡面算量 + 直立锁边金属板（Standing Seam）逐张下料清单 + 瓦片损耗与锁死报价 PDF（与 `#4 FrameCut` 严格区隔）。 |
| `#14` | **P0** | `[TODO]` | `-` | `-` | `-` | `-` | **BlurVault** | 端侧 AI/隐私：批量打码 | `$9.99` | **85** | Apple Vision + ML Kit 全离线批量识别人脸/车牌/证件 + 多页 PDF 彻底涂黑（非浮层）+ 一键抹除 EXIF，半价切入对标 `Redactly`（`$24.99`）。 |
| `#15` | **P1** | `[TODO]` | `-` | `-` | `-` | `-` | **RigVolt** | 蓝领/户外：房车/船用离网电工 | `$14.99` | **84** | 12V/24V/48V 往返回路 ABYC 线径（AWG↔mm²）与压降 + LiFePO4 低温降额电池组 + 保险丝匹配 + 接线 BOM PDF（与 `#6 VoltRun` 严格区隔）。 |
| `#16` | **P1** | `[TODO]` | `-` | `-` | `-` | `-` | **WeldBead** | 蓝领：焊工与金属加工 | `$14.99` | **83** | SMAW/GMAW/FCAW/GTAW 焊材重量（lb/kg）、熔敷率、热输入、碳当量预热温度、保护气消耗与焊接工单成本 PDF（与 `#1 PipeRule` 严格区隔）。 |
| `#17` | **P1** | `[TODO]` | `-` | `-` | `-` | `-` | **HydraSpec** | 蓝领：重型机械/农机液压 | `$19.99` | **82** | 极度蓝海；油缸推拉力/回程速度、泵马达排量/GPM/扭矩、软管内径流速压降、功率与油箱散热排查单。 |
| `#18` | **P1** | `[TODO]` | `-` | `-` | `-` | `-` | **PlumbFlow** | 蓝领：商业/住宅水暖管道 | `$14.99` | **80** | IPC/UPC 给水/排水当量（WSFU/DFU）管径查表、排水管坡度跌落、热水器恢复率、水泵扬程（TDH）与 PDF 验收表。 |

---

## 三、本轮淘汰 / 避坑红海清单（DO NOT BUILD）

| 淘汰方向 | 淘汰原因（实证） |
|---|---|
| **通用混凝土方量计算器（Concrete Slab Calc）** | App Store 头部 `Concrete Calculator Plus`（Inch Calculator）已有 **27,000+ 评分、4.8★ 且完全免费无广告**，正面硬刚无性价比优势。 |
| **通用 PDF 扫描仪 / 泛文件管理 / 相册清理 / VPN / 万能遥控器** | 重度买量红海 + 高审核风险（4.2 / 4.3）。 |
| **通用单位换算 / 基础计算器 / 简单倒数日** | 极易触发 Apple 4.2（功能过简），且无付费溢价。 |
