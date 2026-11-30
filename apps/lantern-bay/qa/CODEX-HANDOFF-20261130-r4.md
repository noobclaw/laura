# Codex R4 交接 · 2026-11-30

基线：先 fetch 远端 QA 分支并 fast-forward merge 至 `cb560f7`。范围是 UX-06～UX-12 的入口和布局；玩法、关卡、评分、建设消耗、奖励、存档格式和 UTC 日键保持原样。受保护文件摘要见 `evidence/codex-r4/protected-baseline.json`。

## 布局与入口

- 首页：跟随实际进度章，岛屿放大；签到、建设、航线浮动图示，底部分页，一个两行大主按钮。建设卡/建筑卡/规则移入建设面板；规则内保留各章建设选择，避免已通关章节的未完建设无法再访问。首次主按钮仍进入教学。
- 牌局：顶栏只留站数、返回、设置；得分一个数字；连消≥2时合并显示连消和本段分。前三站才显示基本操作提示；只保留抽牌角标，万能牌数放底牌角。后三个工具改纯图示。规则和投影命中不变。
- 结算：小于屏高45%，标题、得分、最长连消；去建设/下一站互为主次，右上分享。首通星飞往顶部余额；减少动效用静态余额确认。计分/发星仍走原事务。
- 航线：章节左右切换，十站和原映射不变；一个出发按钮。章内全部完成后同一个按钮进入自由航行；航站仍可回玩。首页重复返回、每日入口和底部按钮墙移除。
- 设置：语言第一行，分组列表、七个真正的 CheckButton 开关、右上 ✕；列表在短屏可滚动。评分与意见反馈仍为独立可点行，发布门禁不变。
- 商店：紧凑横卡；支付未配置时价格位仅显示“即将开放”，无假购买按钮。免费牌背留在外观页。恢复购买是底部文字链接，仍走原网关。
- 签到：UTC 本周七天、已领 ✓/今天描边/未来普通态，标题贝壳余额；原每日胜局连胜里程碑压成进度条。唯一按钮领取后切换为今天牌局。换新时间藏于 ⓘ，未改变时区日键、防回拨或奖励。

**主按钮规则的明确适用边界：** 有推进动作的首页/建设/牌局/结算/航线/签到严格一个；设置是即时生效的偏好列表，未接支付的商店只提供说明和恢复链接，两者为零，绝不拿关闭或虚假购买充作主按钮。这与 UX-10 要求删除橙色关闭、UX-11 要求移除未开放购买按钮一致。测试分别锁定 1 和这两个明确的 0，不笼统声称所有页面恒为 1。

## 旧断言逐条适配记录

| 文件 / 断言 | 旧布局依赖 → 新等价校验 | 理由 |
|---|---|---|
| validate_chapter / zero-stars-offers-play-instead-of-dead-build-button | 首页 `controls.build` 的缺星文案 → `controls.play` 可用且文案出发，建造数仍0 | 首页只保留一个推进动作 |
| validate_chapter / construction-0/1/2-right-scene-and-budget | 先进入对应章建设面板再执行原 build；预算/已建数量/场景校验不变 | 首页现在跟随进度章，第10站完成会进入下一章 |
| validate_chapter_render / construction-has-original-star-motion、construction-effect-cleans-up | 动画夹具保留第一章尚未完成的 best，显式打开第一章首页 | 避免完成10站后新首页跳下一章；仍检查真实粒子与清理 |
| validate_claude_fixes / c03-language-first-settings-row | 按全树局部 y 最小找按钮 → 命名 LanguageRow 为列表 y=0 且语言文案开头 | 右上 ✕ 的局部坐标不应被误当作列表第一行 |
| validate_claude_r2 / r2-harbor-info-first-chapter-rule | 首页直接 ⓘ → 首页建设面板中的 ⓘ | 规则入口按 UX-06 搬迁，原说明仍检查 |
| validate_claude_r2 / r3-later-building-card-has-own-description、r2-harbor-info-chapter-four-rule | 选章后打开建设面板，校验原建筑描述/章规则 | 卡片从首页搬入建设面板 |
| validate_claude_r2 / r2-view-shows-wild-count | tip_label 追加万能牌数 → wild_label 的 ★×1 | UX-07 万能牌角标化；发放/消费测试保留 |
| validate_claude_r2 / r3-singular-star-text | 首页“1 Stern” → ★ 1 胶囊；翻译单数资源检查不变 | 首页货币只显示图示与数字 |
| validate_expansion / calendar-opens-from-home | controls.claim → controls.action | 签到合并为一个动作 |
| validate_expansion / claim-delivers-and-disables-button | 领取按钮禁用 → 一枚贝壳到账且按钮变为今天牌局 | 不再留一个禁用按钮；同日重复领取校验保留 |
| capture_expansion / actual-pointer-claims-one-shell | 同上，使用实际指针点 action 并核对到账/新动作 | 与正式截图脚本保持同一入口 |
| validate_localization_store / 每语言每尺寸 *-buy-disabled | 禁用 purchase → purchase 和免费外观入口均不在商店 | UX-11 明确要求移除禁用购买按钮、免费牌背移走；商品网关不可购买检查保留 |
| validate_art_r2 / praise-five-tiers-clear-of-all-hud-* | 只检查可见 HUD 的交叉 | 已隐藏/废弃的标签不应占用画面；仍检查全部可见 HUD |
| validate_navigation / site-0/1/2-shows-correct-name-and-clear-action | 先从首页实际点建设，再点三个建筑卡 | 保留逐卡真实点击和描述校验 |
| validate_navigation / home-route-button-opens-voyage | 建设面板退出首页后点航线 | 对应新层级 |
| validate_navigation / voyage-boat-and-ten-stops | 旧 chapter1 页签位置 → 新 next_chapter 箭头 | 原十站/小船和遮挡校验保留 |
| validate_navigation / chapter-three-stops-21-to-30 | 点旧 chapter2 → 连点两次下一章箭头 | 校验航站真实映射不变 |
| validate_codex_r3 / UX02-one-orange-cta-at-0/1/2-stars | build/play 两按钮互斥 → 单一 play 按钮按状态切出发/建设 | 新首页结构 |
| validate_codex_r3 / UX02-tabs-and-build-cards-retain-positions-0/1/2 | 原固定坐标 → 无首页章页签且有建设入口，原账本不变 | 旧坐标是本轮明确要求删除的布局 |
| validate_codex_r3 / UX02-one-orange-cta-after-site-selection-0/1/2 | 点首页 site2 → 点建设入口后仍唯一主按钮 | 新入口的等价层级校验 |
| validate_codex_r3 / UX05-rule-details-open-with-readable-font | 先建设面板再 ⓘ | 原规则和字号门槛保留 |
| validate_codex_r3 / UX03-one-orange-claim-before-claiming、UX03-one-orange-daily-game-after-claiming | claim/play 双按钮互斥 → action 单按钮换文案/回调 | 领取和到账检查保留 |
| validate_codex_r3 / UX03-real-days-only-no-blank-sixth-row | 当月30格/5行 → 本周7格/1行 | UX-12 明确要求取消整月 |
| validate_codex_r3 / UX04-free-back-preview-fills-gap-under-products | 商店内 looks 位置 → 商店不含 looks | 免费牌背移到外观页 |
| validate_codex_r3 / UX04-price-button-keeps-room-for-local-prices | 未配置450px假按钮 → 无 purchase 且原3个打赏商品仍存在 | UX-11 移除禁用购买，不改变目录/权益 |

R3 回归截图输出改到 `qa/results/codex-r3-regression/`，不覆盖已经提交的历史 R3 证据。纯显示文字新增外置键，不改现有经济/玩法字段；字型补充和资产清单同步更新。

补充适配：

- `validate_daily/daily-entry-in-voyage-panel`：从旧航线按钮改为首页签到→单一 action，仍验证可进入原每日玩法。
- `validate_daily/daily-view-uses-todays-deal`：保留真实当日牌序校验，顶栏改为每日牌局标题；日期仍从 `daily_date` 校验。
- `validate_daily/daily-result-panel-shows-streak`：连胜信息搬到签到页；通关后打开签到验证同一连胜值，原结果记录/存档断言保留。
- `validate_localization_store/*-restore-honest`：使用新的单行未配置提示 `r4_restore_unavailable`，仍不宣称恢复成功。
- `validate_chapter/construction-0/1/2-double-tap-is-idempotent`：显式在同一章建设面板重试，原幂等账本比较不变。

## 验证与交付状态

本轮完整回归报告见 `results/summary.json`，R4 专项见 `results/codex-r4-report.json`。指定截图为真实 Godot GL 桌面窗口渲染，使用隔离存档和受控状态；并非实体手机截图。真实手机、原生分享、真实 StoreKit 购买不属于本轮已验收范围；未签名/上传新的 iOS 包。


额外检查：重试确认的关闭也改为 ✕，自由布局选择使用选中态而非第二个橙按钮；新增两种弹层的主按钮/点击数量/无整宽关闭检查。免费布局的选择行为和新开局规则保持原样。

浏览器复核：重新导出 Web 到原 8766 本机预览，恢复用户现有进度（当时已完成2站、建设1/3）；实际点首页设置、右上 ✕ 返回。浏览器截图另存 `browser-*.jpg`，不与 390/720 精确尺寸证据混用。没有领取用户签到、改用户开关、消费星或改用户存档。

最终本地结果：17组 / 1561项通过（R4专项602项），116张精确尺寸截图。另对最终提示互斥修复复跑 Claude R2 的19项；受保护13文件、12个业务函数及全部原翻译值摘要/值对照均未改变，见 `evidence/codex-r4/invariance-report.json`。无实际支付、无新 iOS/TestFlight 上传。
