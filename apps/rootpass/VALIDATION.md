# Rootpass（管匠）— 需求验证（六步）

> 日期：2026-12-06 · 数据：`demand-market`（美区 pipe offset / pipefitter / pipe fitting calculator / pipe calculator / rolling offset / 模板类 8 词前 20）、`demand-reviews`（Pipe Trades Pro、Construction Master Pro）、商店描述逐条读（Pipe Calc Elite、Pipe Fitting、ISOFITTER、ASME Toolbox、Spoolset）
> 前情：同日「工地买断计算器」按 Q2=否 否决（见 `kb/需求验证/2026-12-06-工地买断计算器.md`）。**用户 12-06 18:20 拍板仍做管工版，要求「卖 9.9，功能更强大，界面更漂亮，还更便宜」。** 本文件按用户拍板重写 Q2 的口径：不是「有没有买断替代」，而是「有没有一个 app 把管工要的东西做全、做好看、且买断」。

## 结论：三问
| 问题 | 结论 | 关键证据 |
|---|---|---|
| Q1 真的需要吗？ | **是** | Pipe Trades Pro 4,469 评分；管工主词前 20 里 2026 年新上 6–9 个，开发者和用户都在涌入 |
| Q2 现有办法不够好吗？ | **是（限定：「全 + 好看 + 买断」三者同时满足的没有）** | 见下方缺口表：买断的（Pipe Calc Elite $19.99）没有模板、没有 ISO、没有法兰、只有英文；有 ISO/3D/法兰的（ISOFITTER）是订阅 $49.99/年；免费多语言的（Pipe Fitting）带广告、没有管材数据和模板；**1:1 可打印的缠绕模板（鱼嘴/马鞍/斜接/斜三通）没有任何一个在维护的 app 做** —— 唯一的 Pipe Saddle Layout Calculator $4.99 · 8 评分 · ★3.12 · 2021 停更 |
| Q3 有人愿意付费吗？ | **是** | Pipe Calc Elite $19.99 买断 184 评分；Pipe Trades Pro 订阅差评原话「Let me purchase」「Ill buy it once」「Used to be a one time charge」；ISOFITTER 订阅仍有 53 条 ★4.96 |

**判定**：用户拍板进入立项。**最危险假设**：苹果把它当成「又一个管工计算器」按 4.3(a)/(b) 拒审 —— 防线见 PLAN §18。

## 平台覆盖
| 平台 | 状态 | 备注 |
|---|---|---|
| Google 联想 | 已搜（12-05 discover） | pipe offset / pipefitter calculator 有工具意图词 |
| YouTube 联想 | 已搜 | 以教学视频为主（rolling offset formula 等） |
| TikTok | 未评估：低价值 | — |
| X / Facebook | **未评估：需登录** | — |
| 小红书 | 不适用 | 美区英文工种 |
| Reddit（r/Pipefitter、r/Welding、r/Plumbing） | **未评估：Reddit 被 Claude 浏览器扩展屏蔽** | 待用户复制 |
| App Store 前 20 | 已搜 8 个主词 | 见下 |
| watcha.cn / Product Hunt | 不适用 | — |

## 3. 应用商店（美区，12-06，节选真同类）
| App | 价格 | 评分 | 均分 | 最后更新 | 语言 | 模板 | ISO | 法兰 | 管材数据 |
|---|---|---|---|---|---|---|---|---|---|
| Pipe Trades Pro Calc | 免费+订阅 | 4,469 | 4.80 | 2025-07 | EN | ✕ | ✕ | ✕ | ✓ |
| Pipe Calc Elite | **$19.99 买断** | 184 | 4.82 | 2026-10 | EN | ✕ | ✕ | ✕ | ✓ 7 材质 |
| Pipe Fitting | 免费+广告 | 141 | 4.67 | 2026-11 | 30+ | ✕ | ✕ | ✕ | ✕ |
| ISOFITTER | 订阅 $7.99/月 $49.99/年 | 53 | 4.96 | 2026-12 | EN | 「打印分享」 | ✓ 含 3D | ✓ | ✓ |
| Pipe Fitting & ASME Toolbox | 免费+去广告 | 25 | 4.84 | 2026-06 | EN | ✕ | ✕ | ✓ 表 | ✓ |
| Pipe Saddle Layout Calculator | $4.99 | 8 | 3.12 | 2021 | EN | 马鞍 | ✕ | ✕ | ✕ |
| Pipe Fitter Calculator | $5.99 | 36 | 3.61 | 2017 | EN | ✕ | ✕ | ✕ | ✕ |
| Spoolset / Tackline / Spoolhand / Rollwise 等 2026 新品 | 免费/小额 | 0–3 | — | 2026 | EN | ✕ | ✕ | ✕ | 部分 |

## 4–5. 卡在哪 / 评价整理
| 问题 | 来源 | 我们能解决？ |
|---|---|---|
| 订阅：要年付、试用立即扣费、工地没信号验证不了订阅就打不开、已买实体计算器还要付 | Pipe Trades Pro 近 98 条 57 条 1–3★ | ✓ $9.99 一次买断、全离线、不联网校验 |
| 买断的老工具停更、界面老 | Pipe Fitter Calculator 2017、Piping DataBase 2015、Saddle Layout 2021 | ✓ 原生 SwiftUI、iOS 26 设计 |
| 只有英文 | 除 Pipe Fitting 外全部 | ✓ 10 种语言，管工术语按工地叫法 |
| 模板要手画或去网页生成再打印 | 无在维护的 app 做 1:1 缠绕模板 | ✓ 招牌功能 |

## 6. 付费验证
| 方式 | 结果 |
|---|---|
| 商店付费真实体 | Pipe Calc Elite $19.99 · 184；ISOFITTER 订阅 · 53；Pipe Trades Pro 订阅 · 4,469 |
| 原话付费意愿 | 订阅差评要求「一次买断」（多条，见 TEARDOWN） |
| 假门/并排测试 | 未做（用户拍板跳过，按 11-28 Spindle 先例记录） |

**定价依据**：$9.99 一次买断 = Pipe Calc Elite 的一半、ISOFITTER 年费的 1/5；用户 12-06 拍板。
