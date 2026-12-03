# Spindle — 质量验收（tool-app-sop 第 7–8 步）

**验收 = 按 TEST-CASES.md 把用例真的跑一遍，看 `qa/TC-RESULT-<build>.md` 说话。** UX 标准 = tool-app-factory `03-UIUX.md`（G6b ≥75 且无 V1–V9 否决）。

## 1. M1 出口（全过才记「🧪待验收」）
| # | 闸 | 判定 | 证据 |
|---|---|---|---|
| A1 | 编译 | CI 零错误 | `spindle-ci` 分支 summary.txt |
| A2 | 单测 | U 类 100% 通过 | TC-RESULT |
| A3 | UI 自动化 | A 类 100% 通过；连点巡游 0 崩溃 | TC-RESULT + ui-shots |
| A4 | 用例执行 | TC-RESULT 中 M1 用例 0 条「未测」（M/D 类可标「待人工」，但必须列出），P0/P1 自动用例全过 | TC-RESULT |
| A5 | 多语言 | 覆盖率闸门通过；en/zh-Hant/ja/de 截屏亲眼看过 | l10n.txt + 截屏 |
| A6 | 审计 | 独立子代理按「装到真机什么会坏」审一遍，P0/P1 修完复审 | 审计记录 |
| A7 | 美观 | G6b ≥75 且无否决 | UIUX 评分 |
| A8 | 人工用例 | M 类 P0/P1 跑完存截屏；P2 挂起 ≤3 条写原因 | 本文件第 5 节 |

## 2. 发布出口（全过才记「📦可发布」）
R1 D 类 P0 全过（TC-PLY-03/04、TC-SRC-04/06、TC-OFF-03、TC-IAP-08）· R2 G8a 八面无 P0/P1 · R3 审核说明写明示范唱片架 · R4 ASC 建 App 与 `com.laura.spindle.pro_unlock`、价格先设、首个 IAP 网页「Add for Review」· R5 App Privacy「不收集」、PrivacyInfo 齐 · R6 CI 自录英文审核视频 · R7 内购/分享/好评 P0 全过 · R8 上架以 iTunes lookup 为准。

## 3. 缺陷分级
P0 崩溃、丢曲库、付费不生效、密码泄露、审核红线 → 阻断；P1 核心流程错、语言明显错、UX 否决 → 阻断该里程碑；P2 可带入 M2 并记录。

## 4. 需要用户做的事
1. ASC 建 App 记录（`com.laura.spindle`，名称 Spindle）与非消耗型内购 `com.laura.spindle.pro_unlock`（$9.99）。
2. 真机验收第 PLAN 17 节的 7 项（需要真实 NAS）。

## 5. 验收记录
| 日期 | 里程碑 | Build | 用例（通过/失败/未测/待人工） | A/R 结果 | 结果表 | 挂起 | 结论 |
|---|---|---|---|---|---|---|---|
| 2026-11-29 | M1 | 108（09535ab） | 77 / 0 / 0 / 16 | A1–A5 ✅；A6 ✅（独立审计 0 🔴、8 🟡 全修，复跑全绿）；A7 ✅ G6b 86；A8 部分（见下） | `qa/TC-RESULT-108.md`（spindle-ci 分支） | 16 条 M/D 待真机 | **🧪待验收** |

### 5.1 A6 审计（2026-11-29，独立子代理，只读）
0 条 🔴。8 条 🟡 已全部修复并经 build 108 复跑：卡顿看门狗改用墙钟计时且重连不清零重试数（TC-PLY-06）；网络失败改为暂停并显示原因，不再连跳整个队列；密码错误显示「用户名或密码被拒」而非「已取消」（TC-SRC-05，新增单测）；删除来源/改密码时清除系统存的服务器凭据；新增「更新登入資料」页；失效的文件夹书签自动刷新、「重新扫描」会重试打开；离线与示范歌曲排除 iCloud 备份；ATS 例外（用户自有 http 服务器）；「Unknown Artist/Album」本地化；睡眠渐弱中按播放会取消渐弱。⚪ 级（下载用前台会话、保存失败提示等）带入 M2。

### 5.2 A7 G6b（看 build 106–108 的 en/zh-Hant/ja/de 巡游截屏 + 深浅色 + 最大字号）
首屏工具化 13 · art direction 14 · 字阶 9 · 色彩 9 · 形状 9 · 空/错/加载态 8 · 交互手感 8 · 动效 8 · 无障碍 4 · 图标 4 = **86**，无否决。截屏发现并已修：德文「Abspielen」被截断（下载移到导航栏）、最大字号首页卡「Sour/ces」断词（改纵排）、深色下唱片边缘消失（加 vinylRim）、分享卡锭子下多一圈橘色描边（删）、关闭付费页会连带关掉设置（付费页改由最上层弹出）。

### 5.3 A8 人工用例
- 已由截屏证实：TC-IAP-06（模拟器连不到 App Store 时显示错误与重试、不显示假价格）、TC-STORE-01（listing 每条卖点 App 内可达；副标题已改为「NAS, WebDAV & offline music」，不再暗示原生 SMB）、TC-UX-04（与 Accord/Groovelens 首屏骨架：原型、字体、形状、图形语言、首屏结构 5 项均不同）。
- 待真机（需用户）：TC-IAP-02/03（沙盒购买与恢复）、TC-PLY-03/04（锁屏/后台、耳机拔出）、TC-SRC-04/06（真实 Synology）、TC-OFF-03、TC-IAP-08 等 D 类，以及 P2 的 TC-PLY-08/13、TC-SHR-04。

### 5.4 隐私页规矩（2026-11-29 用户定，tool-app-sop 铁律 6）
build f1d69ec：95 例 78 过 / 0 败 / 0 未测 / 17 待人工。设置第一屏「语言」下一行即「隐私政策」（TC-SET-04 自动通过，10 语言截屏已看），App 内 SFSafariViewController 打开 `256btc.com/privacy/spindle/?lang=<当前语言>`；付费页底部有隐私链接。隐私页源 `privacy/spindle/index.html`（main 分支，10 语言同页）。**2026-11-29 15:25 已部署**（宝塔终端从 raw.githubusercontent 拉取，21,857 B）；Chrome 实开 `https://256btc.com/privacy/spindle/` 10 种语言逐一切换：标题、`<html lang>`、8 节正文、`?lang=` 全部正确 → TC-SET-05 ✅。

### 5.5 App Store Connect（2026-11-29，Claude 在 Chrome 里建，用户已登录）
- ✅ 开发者后台注册 bundle ID `com.laura.spindle`（说明 Spindle）。
- ✅ ASC App 记录：Apple ID **6840793076**，名称「Spindle: NAS Music Player」，主语言 English (U.S.)，SKU `spindle-ios`，用户访问=全部。
- ✅ 内购 `com.laura.spindle.pro_unlock`（Apple ID 6840793179）：非消耗型，参考名 Spindle Pro，**$9.99（美区为基准，175 个地区）**，10 语言显示名与描述，审核备注已填。
- ✅ App 信息：副标题（en）、分类 Music / Utilities、内容权利「不含第三方内容」。
- ✅ App 隐私：隐私网址 `https://256btc.com/privacy/spindle/`，问卷答「不收集数据」（已保存，**未发布**）。
- ⏸ 待用户确认：① 内购开启家人共享（开启后不可关闭；付费页文案写了「与家人共享」）；② 发布隐私回答（带「回答属实」声明）。
- ⏳ 待做：年龄分级问卷、9 种语言的副标题与商店文案、截图（需 TestFlight 包）、内购审核截图、TestFlight 出包 job。

### 5.6 TestFlight 前独立审计（2026-11-30，子代理，只读）
结论 GO，0 🔴。5 🟡 已修：本地网络被拒/首次弹窗不再误报「你已离线」（-1009 + userInfo 含 local network → localNetworkDenied）；「更新登入资料」密码留空 = 保留原密码；清服务器凭据后重建同服务器所有来源的客户端，测试连接失败不再清凭据；`appStoreID = 6840793076`（设置「为 Spindle 评分」直达写评论页）；设置第一行改为 Language（Pro 卡片移到语言/隐私/来源组下方，TC-SET-01 与测试同步）。⚪ 已修：付费页隐私链接改 App 内打开；播放新歌取消睡眠渐弱。⚪ 未修（M2）：Unknown Artist 以扫描时语言写入。

### 5.7 送审准备（2026-11-30）
- TestFlight 1.0.0 (3)（含首页「把你的音乐带进来」卡片）已上传、处理完、内部群组自动可用。
- G8a 八面审计（子代理）：P0「隐私未发布」与 P1「家人共享未开」在审计时已完成；P1 关键字含 QNAP/Nextcloud 商标 → 已从 10 语言关键字移除并加断言；P1 审核视频未进仓 → `store/review/spindle-tour.mp4`（3:52）已提交；P1 meta 步骤先删截图 → 脚本加前置检查、截图已提交；P1 审核备注 → 写明无 NAS 也能打开付费页的路径。P2（评分前置卡分流、文件选择失败无提示）带入 M2。
- G8b ASO：`store/aso.md`，主词 nas music player 头部弱（0–1,295 评价）。
- ASC（API，build 3）：10 语言 App 信息与版本文案、分类 Music/Utilities、年龄分级（复制 Accord，4+）、截图 4 语言×6、审核联系人/备注/录屏、内购审核截图与备注；App 免费、174 地区（不含中国大陆：需 AIGC/安全评估备案）；隐私「不收集数据」已发布；内购家人共享已开（不可关）。内购状态 Prepare for Submission。
- **未过：R1 真机 D 类 P0（锁屏/后台、拔耳机、真实 Synology、离线、沙盒购买与恢复）—— 等用户在 TestFlight 1.0.0 (3) 上测完再送审。**

### 5.8 送审（2026-11-30 18:05 PT，用户指示「上架吧」）
- 最后一轮 CI（d5dd549，与 build 3 同代码）：96 例 79 过 / 0 败 / 0 未测 / 17 待人工。
- 第一次 API 送审（17:57）只带了版本：`reviewSubmissionItems` 不接受 `inAppPurchaseV2` 关系（409）。已撤回（Developer Rejected），在网页对内购按「Add for Review」建草稿，再由脚本加入版本并提交 → **WAITING_FOR_REVIEW，含 Spindle Pro + iOS 1.0 (3)**。脚本已改为没带上首个内购就拒绝提交。
- **R1 真机 D 类未做即送审**：用户 11-30 明确指示上架，未回报真机测试结果。若审核期间用户真机发现 P0，撤回修复。

### 5.9 过审上架（2026-12-02）
App Review 完成（11-30 18:04 提交，约 1 天），版本 1.0 (3) 状态 Ready for Distribution；美区商店页 https://apps.apple.com/us/app/id6840793076 实查可见「Free · In‑App Purchases」。R8 上架后核对：商店页可见 ✅；真机 D 类与沙盒/正式购买仍待用户回报。
