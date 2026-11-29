# MONETIZATION · Lantern Bay: Solitaire（Claude，2026-11-29）

前提（用户 2026-11-29）：**iOS 目前不放广告。** 所以收入只来自 App 内购，留存只靠内容和每日系统。最终价格由用户拍板；所有平台规则在接入当天按官方文档再核一次。

## 1. 同类头部对照（App Store 美区，2026-11-29 查）

| App | 模式 | 内购 | 每日系统 |
|---|---|---|---|
| Solitaire Grand Harvest（Playtika） | 金币/道具/转盘，含开箱，美区 18+ | $1.99–$9.99，部分地区挂到 $199.99 | 每日登录礼、收菜、转盘 |
| Tiki Solitaire TriPeaks（GSN） | 金币 + Wild Card | 含「Daily Bonus Restoration $2.99」（付费补签） | 每日奖励 |
| TriPeaks Solitaire（MobilityWare） | 广告 + 订阅 | Premium $1.99–$9.99：去广告、提前玩每日挑战、4 套独家主题 | 每日挑战 |
| TriPeaks Solitaire—New Classic（NeverBored） | 广告 | Remove Full-Screen Ads $2.99 | — |
| Tri Peaks Solitaire（FeinGames） | 无广告卖点 | 打赏 $0.99 / $2.99 / $9.99 | — |
| Microsoft Solitaire Collection | 广告 + 订阅 | $1.99/月或 $9.99/年（长期被批评） | 每日挑战 |

结论：不放广告的小团队，可行的只有「外观/内容买断」和「打赏」两种。金币、体力、补签、开箱是强迫付费感的来源，本作不做。

## 2. 方案：免费游玩 + 一次性买断 + 打赏（不放广告）

**永远免费、永不收费**：现有 40 关、4 种自由布局、教学、撤销/提示/重试（不限次）、贝壳和罗盘牌背、首章到第四章的港湾建设、每日一局。

| 商品 ID | 类型 | 内容 | 建议价（美区档） | 何时能上 |
|---|---|---|---|---|
| `com.laura.lanternbay.tip.small` | 消耗型 | 打赏「请灯塔守护人喝杯茶」，只换一句感谢 + 港湾里一盏小灯笼（纯装饰，可重复） | $0.99 | **第一个可上**，不依赖新内容 |
| `com.laura.lanternbay.tip.medium` | 消耗型 | 同上，换一只海鸥装饰 | $2.99 | 同上 |
| `com.laura.lanternbay.tip.large` | 消耗型 | 同上，换一艘彩帆小船装饰 | $4.99 | 同上 |
| `com.laura.lanternbay.theme.garden` | 非消耗型 | 贝壳花园完整主题：场景、牌背、牌局背景、配色、音效 | $1.99 | 花园 `content_ready=true` 之后 |
| `com.laura.lanternbay.chapter.isles` | 非消耗型 | 第 41 关起的新章节包：≥20 关新牌局 + 一套新港湾建设场景 | $2.99 | 新章节做完之后 |

规则：
- 所有付费内容**只改外观或增加新内容，不提高胜率**；不卖撤销、提示、重试、体力、金币。
- 价格从 StoreKit 取本地化价格显示，不写死货币符号。
- 打赏是消耗型，每次购买都发一次装饰，不需要恢复；主题和章节包是非消耗型，必须支持恢复购买。
- 商店里写明「这些购买都是可选的，不会让你更容易赢」。
- 不做订阅：内容量撑不起持续付费（这也是对微软订阅口碑的教训）。

## 3. 每日系统（没有广告时，留存只能靠它）

1. **每日一局**：每天 UTC 0 点按日期生成同一副牌（全球同题），用已有离线求解器筛出可解牌序，按 `bay_sim.py` 的机器人胜率控制在 30–70%。打完出成果卡（分数、连消、用时），接 AF-05 分享。
2. **连续天数日历**：连续完成每日一局，按 3 / 7 / 14 / 30 天发**港湾装饰品**（不发货币、不发撤销次数）。断签只重置计数，**不卖补签**，已拿的装饰不收回。
3. **第 11–40 站的局外成长（D-02）**：每 10 关一章，第二到第四章各 3 项建设，首胜给星，规则同首章；全部免费。
4. 不设体力、不设失败等待，不推送骚扰（每日提醒默认关，用户手动开）。

### 3.1 保护付费：免费奖励不能替代付费商品（用户 2026-11-29 要求）

每日系统是为了把人留住、让人愿意付费，不能把付费内容白送掉：

| 规则 | 具体做法 |
|---|---|
| 免费和付费不重叠 | 每日/连续天数奖励只给**小装饰**（旗子、花盆、长椅这类港湾摆件），**永远不给牌背、整套主题、牌局背景、新关卡**——这些只在付费商品里 |
| 打赏奖励独占 | 灯笼、海鸥、彩帆小船只能通过打赏获得，不出现在任何免费奖励里 |
| 免费成长有上限 | 第二到第四章建设只覆盖现有 40 关；第 41 关以后的新关卡和新港湾场景只在付费章节包里 |
| 付费有可见的位置 | 港湾里预留主题和章节包的「空位」和预览（例如花园的路牌），点开是预览加商店，不弹窗、不打断牌局 |
| 每日一局不变成「免费章节」 | 每日牌局只用现有 4 种布局，不推出新布局；新布局归付费章节包 |
| 不贬值 | 免费内容不随活动永久加送付费级外观；限时活动的奖励也不能是付费商品的同款或换色版 |

验收：列出全部免费奖励与全部付费商品内容，逐项比对，**重叠数必须为 0**，写进 TC-RESULT。

## 4. iOS 内购技术路线（Godot 4.4.1）

- **推荐**：`atlasapplications/godot-store-kit`（MIT，StoreKit 2，标注支持 Godot 4.4）。备选 `hrk4649/godot_ios_plugin_iap`（MIT，Swift StoreKit）。
- **不用**：官方旧 `godot-ios-plugins` 的 InAppStore（还是 StoreKit 1，有开发者反馈恢复过往购买不稳定）。
- 沿用现有边界 `code/commerce_gateway.gd`：把同步桩改成异步，加 `products_loaded / purchase_succeeded / purchase_failed / purchase_cancelled / purchase_pending / restored` 信号；权益另存一个带版本号的 `entitlements`，只在 StoreKit 2 交易校验通过后写入，**不和 `card_back` 免费偏好混用**。
- 必测闭环：拉取商品与本地价格 → 购买成功 / 取消 / 失败 / 待批准（家长同意）→ 重复回调不重复发放 → 重启恢复 → 换设备恢复购买 → 退款撤销权益 → 断网 → 网页版不调用原生支付。用 Xcode StoreKit 配置文件 + TestFlight 沙盒账号测。
- 隐私：本方案不收集数据、不放广告 SDK、不需要 ATT 弹窗，隐私标签可填「不收集数据」。

### 4.1 必须进 Godot 的 iOS 包（用户 2026-11-29 要求）

最终交付物是 Godot 4.4.1 导出的 iOS 签名包，内购必须在这条链路里跑通，不能只在编辑器或网页版里能用：

1. **先验插件能不能打进包**：在 `.github/workflows/lantern-bay-ios.yml` 的 `mode=build` 里加上插件，用现有的 Godot 4.4.1 官方模板导出 → Xcode 归档 → 签名导出 IPA。`ARCHIVE SUCCEEDED` 且 IPA 里能找到插件框架，才算选定；godot-store-kit 不行就换 hrk4649，两个都不行再自行用 Swift 写一层 StoreKit 2 桥。
2. **锁版本**：插件按发布版本号和 SHA256 固定，放进仓库（或工作流里下载后校验），和 Godot 模板一样不随网络漂移；许可证放进 `THIRD_PARTY_NOTICES.md`。
3. **导出配置**：`export_presets.cfg` 的 iOS 预设启用插件；`In-App Purchase` 能力随描述文件自动带上，打包后用 `codesign -d --entitlements` 回读确认。
4. **没有插件时不坏**：Mac、网页、编辑器里 `Engine.has_singleton(...)` 为假时，商店显示「此平台暂不支持购买」，不报错、不模拟成功。
5. **在真包里测**：沙盒测试走 TestFlight 的这个包（Build ≥4），测第 4 节列出的全部闭环；`qa/IOS-DELIVERY-*.json` 增加 `iap_plugin`、`iap_sandbox_test` 两个字段如实记录。
6. **构建号**：每次带内购的改动都重新 `mode=build` 出新 build，再 `mode=distribute` 发到 `Lantern Bay Internal`（该组开着自动分发，工作流里把 422「Cannot add internal group to a build」视为已在组内并回读确认，不报失败）。

## 5. App Store Connect 要建的东西（Claude 代建，建前再请用户确认一次）

- 付费 App 协议、银行与税务：**用户本人**在 App Store Connect「Business」里完成（Claude 不碰）。
- 先建 3 个打赏商品（消耗型）+ 审核截图；主题和章节包等内容做完再建。
- 每个商品 10 语本地化名称与描述，和游戏内语言一致。

## 6. 以后如果要放广告

用 Poing Studios 的 AdMob 插件（MIT，Godot 4.2+，Android/iOS 同一套 API）。届时需要：AdMob 账号、ATT 授权弹窗、隐私标签改为收集设备标识、年龄分级复核；并加「去广告」一次性内购 $2.99。只在局间出现，前 10 站不出现，牌局中途永远不出现。

## 7. 结论

| 项 | 结论 |
|---|---|
| 是否强迫付费 | 否：付费全为可选外观/内容/打赏，不影响输赢 |
| 定价 | 合理（按同类同档）；**未经真实转化验证**，上线后看打赏点击率再调 |
| 能否马上收钱 | 打赏 3 档可在下一个版本上；主题、章节包要等内容 |
| 最大风险 | 没有每日系统和第 2–4 章成长，留存撑不起任何收费 → 第 3 节优先于第 2 节 |

## 交给 Codex 的任务（可直接转发）

```
在 noobclaw/laura 的 claude/lantern-bay-qa 分支（基于最新 main）按 apps/lantern-bay/qa/MONETIZATION.md 实现：
1) 第 3 节每日系统：每日一局（可解性用离线求解器验证、机器人胜率 30–70%）、连续天数日历（只发装饰，不卖补签）、第 11–40 站第二到第四章港湾建设（规则同首章）。
   严格遵守 3.1「保护付费」：免费奖励只发小装饰，与付费商品重叠数为 0。
2) 第 4 节内购：接 godot-store-kit（StoreKit 2），commerce_gateway 改为异步信号，权益独立存档带版本号；先只上 3 个打赏商品（消耗型），主题和章节包保持 content_ready=false。
   按 4.1 先在 lantern-bay-ios.yml 里证明插件能打进 Godot 4.4.1 的签名 IPA（锁版本+SHA），再写业务代码；顺手修复自动分发组的 422 误报。
   出新 build 后 mode=distribute 发到 Lantern Bay Internal。
3) 打赏奖励的装饰品、日历界面、新章节建设场景属于美术，按 ART-FIX 的标准做并登记素材。
所有新文案 10 语齐全；每项附回归测试，跑全套 run_acceptance.py；不改现有 40 关牌序、计分、2/3/5 星。
做完推送并告诉我提交号；App Store Connect 的商品由 Claude 建。
```
