# Towerless（电波校时）— 需求验证（tool-app-sop 第 -1 步）

> 日期：2026-12-09 · 用户 12-09 15:35 拍板开工（「电波表校时这个做了」）
> 做什么：iPhone 扬声器模拟长波授时电台（WWVB / JJY40 / JJY60 / DCF77 / MSF / BPC），让收不到信号的电波表（Casio Wave Ceptor / G-Shock 电波款、Citizen Eco-Drive 电波款、Seiko、Junghans、La Crosse 电波钟等）几分钟内对上时间。

## 三问

| 问题 | 结论 | 证据 |
|---|---|---|
| Q1 真的需要吗？ | **是** | 电波表在室内、钢筋楼、离电台远（美东、加拿大、澳洲、东南亚）常年收不到信号；Clock Wave 用户：「在安大略，新 G-Shock 收不到 Fort Collins，这个 App 解决了」（加区评论）；「住的地方一直同步不了，用了这个全解决」（西区评论）；Watchuseek 论坛多年持续讨论；Gigazine 2026-01 专文介绍网页版模拟器 |
| Q2 现有办法不够好吗？ | **是** | 付费在位者 Clock Wave（$1.99–2.99，★4.7/261）**末更 2022-11-10**；差评集中在「怎么摆不知道」「要等很久」「试 15 次都不行，换了免费的才成」；新进者 Atomic Sync 有评论说差 2–3 秒、靠激励视频广告；WatchWave 的「WaveTurbo」宣传夸大；没有一个 App 教用户按表的型号找天线位置、锁屏后继续发射、自动换发射方式 |
| Q3 有人愿意付费吗？ | **是** | Clock Wave 停更 3 年仍同时在台/英/美/港 4 区付费榜（11-27 付费榜 v3）；TimeWave 卖 $1.99 终身；WatchWave $0.99 付费 |

## 平台覆盖表

| 平台 | 状态 | 说明 |
|---|---|---|
| App Store 美/加/英/澳/西/保 | 已评估 | Clock Wave、WatchWave、TimeWave、Atomic Sync、Wave Sync Watch、Radio Wave Sync、wwvbgps 页面与评论 |
| 论坛 | 已评估 | Watchuseek「Clock Wave app」长帖、Junghans 免费 App 帖 |
| GitHub / 网页 | 已评估 | kangtastic/timestation（MIT）、radio-sync、dcf77emu、JJY.js（ISC）、web-multiband；只读行为与公开时间码规范，净室实现 |
| Reddit | 未评估 | 本会话被封禁站点 |
| 小红书 / TikTok | 未评估 | 未登录 |

## 竞品一览（12-09 实查）

| App | 价格 | 读数 | 最近更新 | 主要问题 |
|---|---|---|---|---|
| Clock Wave | $1.99（美）/ $2.99（加澳） | ★4.7 / 261（美） | 2022-11-10 | 停更；摆放靠猜；有人试 15 次失败 |
| WatchWave | $0.99 | 少量 | 老 | 宣传「2 波段表也能收任意电台」不实 |
| TimeWave | 免费 + $1.99 终身 | 5 评分 | 2026-07 | 新，评分少 |
| Atomic Sync | 免费 + 激励视频广告 | ★2.5 / 2 | 2026-04 | 差 2–3 秒；广告 |
| Wave Sync Watch | 免费 | ★5.0 / 3 | 2026 | 新 |
| Radio Wave Sync | 免费 + 内购 | — | 老（适配 iOS 16） | — |
| 网页 Time Station Emulator 等 | 免费 | — | 2026 | 需要浏览器常亮；iOS Safari 曾不可用 |

## 结论

三问全「是」→ 进挑刺关（PLAN §13）。最危险假设：**我们的发射在真表上的成功率不低于 Clock Wave**；必须用至少两块不同品牌的电波表实测（见 PLAN §17）。
