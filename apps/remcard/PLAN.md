# 记得 Remcard — 产品规划文档

> 状态:✅ 已做,待真机验收(2026-09-02 导入 + 审计修复后重新出包) · 立项 2026-07-09 · 来源:BACKLOG #2(指数 85)
> 一句话:**离线间隔重复记忆卡——建卡、复习、记住,数据只在这台手机里。**

## 差异化楔子

> **(2026-08-25 按纪律 AB 回填。内容逐字取自本文件 §1「定位与人群」原文,未新写产品定位。)**

**用户为什么选我而不是竞品:Anki 功能强大但界面陈旧、$24.99 劝退新手;云端记忆 app 又要订阅 + 上传数据。Remcard 用同一套经典 SM-2 间隔重复算法,纯本地、无账号、无订阅,一次买断 $4.99。**

**楔子三要素**:① 纯本地 / 无账号 ② 无订阅、一次买断 ③ 价格只有 Anki 的 1/5。

> **2026-09-05 补第 ④ 要素(用户当日批准,v1.2.0 已实现,见下文「FSRS」节)**:调度算法由 SM-2 换成 **FSRS**(Anki 也已内置采用的开源算法;商店文案统一写「内置采用」而非「默认采用」——FSRS 在 Anki 里是否已成默认开关随版本变,「内置」在任何版本都成立),同样记忆效果下复习次数比传统 SM-2 少 20–30%(公开基准数据)。此前楔子只有「便宜 + 离线」,算法本身与 SM-2 系竞品无差别;换 FSRS 后与 AnkiMobile 算法同级,与 Flashcards Deluxe 等仍用 SM-2 的付费在位者形成可验证的差异。

### 纪律 Y 楔子词检索(2026-08-25 首次执行)

| 楔子词 | 区 | 命中 | 有效性自检 | 付费在位者 | 结论 |
|---|---|---|---|---|---|
| `flashcards offline` | us | 23 | ✅ 检到 `AnkiMobile` | `AnkiMobile Flashcards` $24.99/★4.04/2,319 条(ver 2025-09-08);`Flashcards Deluxe` $4.99/★4.49/335 条(ver 2026-08-13) | **楔子未被逐字覆盖**;缺口依据(`AnkiMobile` ★4.04 = 跟踪期唯一完全合规的龙头质量缺口)复验维持 |
| `离线 背单词` | cn | 23 | — | `List背单词` ¥8/★4.80/75,238 条(健康龙头);`刷刷单词` ¥1/★5.00/**5 条 → 纪律 T 伪阳性** | 龙头健康,与 08-22 结论一致 |

⚠️ 08-24 曾用 `spaced repetition offline` 检索,**检不到 `AnkiMobile`(该品 ASO 词是 flashcards)→ 自检未通过、读数作废**。今后不得再用该词。

## 1. 定位与人群

- **解决什么**:背单词/考点/术语靠死记效率低;Anki 强大但界面陈旧、$29.99 劝退新手,云端记忆 app 又要订阅+上传数据。Remcard 用经典 SM-2 间隔重复算法安排复习,纯本地、无账号、无订阅。
- **目标用户**:①备考族(语言/证书/医学术语) ②终身学习者 ③讨厌订阅、注重隐私的工具党。
- **差异化(vs 竞品)**:

| 竞品 | 弱点 | 我们 |
|---|---|---|
| AnkiMobile | 界面陈旧、$29.99 门槛、上手陡 | 现代 Material 3、$4.99 买断、开箱即用 |
| 云端记忆 app(Quizlet 等) | 订阅制、卡片上云 | 一次买断、零网络权限 |
| 系统备忘/笔记 | 无科学复习调度 | FSRS 到期提醒式复习(v1.2.0 前为 SM-2) |
| 仍用 SM-2 的付费记忆卡(Flashcards Deluxe 等) | 算法老、复习量大 | FSRS,同记忆效果少复习 20–30% |

- **卖点文案**:「你的记忆,离线安排」——app 不申请网络权限,商店审核可验证。

## 2. 功能清单

**v1(本次交付,核心闭环)**
- [x] 牌组(Deck):新建/改名/删除;卡片计数 + 今日到期数徽章
- [x] 卡片(Card):正面(问题)/背面(答案)增删改
- [x] 复习会话:按 SM-2 取今日到期卡 → 点卡翻面看答案 → 4 档评分(重来/困难/良好/简单)→ 算法更新间隔与到期日
- [x] 复习进度指示(本轮剩余张数)、无到期卡时空状态引导
- [x] 全本地 JSON 持久化(文档目录),即时保存
- [x] 设置:SM-2 原理说明 + 隐私声明(零网络)
- [x] 免费额度门(免费 2 个牌组,满后引导解锁 Pro;v1 为本地开关,IAP 接入在上架前完成)

**v2(上架后迭代,不阻塞 v1)**
- 备份导出/导入(zip 到分享面板)· 富文本/图片卡面 · 每日提醒通知 · 统计图表(记忆曲线/正确率)· CSV 批量导入 · 桌面小组件今日待复习

**明确不做**:云同步、账号系统、协作、社区共享牌组——违背零服务端定位。

## 3. 页面结构与交互

```
主屏(牌组列表 + 右下「新建牌组」FAB)
 ├─ 点牌组 → 牌组详情(卡片列表 · 顶部「开始复习(N 张到期)」按钮 · FAB 加卡)
 │    ├─ 点卡片 → 卡片编辑(正面/背面)
 │    └─ 长按/滑动 → 删除卡片
 ├─ 复习按钮 → 复习会话(卡面正面 → 点击翻面 → 4 档评分 → 下一张 → 完成)
 └─ 右上设置 → 设置页(壳自带:隐私/关于 + 本 app:SM-2 说明/解锁 Pro)
```

## 4. 技术方案

- **壳**:tool_shell 母版,`RemcardTool implements ToolModule`。
- **算法**:~~经典 **SM-2**(SuperMemo 2)纯 Dart 确定性实现:`ease`(默认 2.5,下限 1.3)、`interval`、`repetitions`;4 档评分映射 quality。~~ **v1.2.0 起改为 FSRS-5**(见「FSRS」节),纯 Dart、确定性(fuzz 按卡片状态取种)。到期日 = 今日 + interval(天)。**有单元测试覆盖调度正确性**。
- **存储**:牌组+卡片序列化为单个 JSON 文件,`path_provider` 取文档目录;千级卡片量内存操作足够。
- **权限**:无。**AndroidManifest 不含 INTERNET**——沿用壳的零网络承诺。
- **依赖**:仅 `path_provider`(存储)。无原生编译、无网络、无三方 SDK ⇒ CI 构建风险极低,本机可 `flutter analyze` + `flutter test` 全验。

**风险与对策**
| 风险 | 对策 |
|---|---|
| 调度算法写错 | 纯函数 + 单元测试(`test/fsrs_test.dart` 27 条:遗忘曲线 / 四档单调 / 重来塌缩 / 迟到复习涨更多 / 难度 1..10 夹紧 / SM-2 迁移 / JSON 往返) |
| 卡片多时列表卡顿 | ListView.builder 懒构建;千级足够 |
| IAP 未接阻塞收费 | v1 本地闸门+牌组计数,上架前接 in_app_purchase(产品 ID `pro_unlock`) |

## 4b. v1.1/v1.2 路线(2026-08-30 竞品实查后定,用户拍板「v1 先占坑、导入随更新走」)

> 实查结论:**「全手动建卡」的间隔重复 app 在市场上已不存在**,头部竞品各修了一条「内容从哪来」的路——现成牌组库(Noji「5 万现成牌组」★4.57/1.4 万条、Brainscape ★4.76/2.1 万条)、从别家导入(SmartCards+ 第一卖点「Don't start from scratch,从 Anki/Quizlet 导入」★4.57/2297 条)、AI 生成(AlgoApp「PDF 转闪卡」★4.67/2 万条、Quizlet ★4.78/110 万条)、笔记转卡(Mochi/RemNote)。另:AnkiMobile 本体仅 ★4.04/2319 条,护城河在桌面生态非 app 本身。「录卡太累」是品类公认第一门槛,v1 一条路都没修,**不阻塞首发,但 v1.1 必须补**。

- **v1.1 粘贴/CSV 批量导入 + 导出备份**(纯本地,~1-2 天):粘贴或选文件,每行「正面,分隔符,背面」一次进几百张;同时补导出(JSON/CSV)——同品类差评第二大点就是「丢数据/无导出」(08-28 纪律 AF 实查)。
- **v1.2 `.apkg` 导入**(zip+sqlite 解析,开发量中等,零联网可行):直接吃 Anki 牌组格式 → AnkiWeb 数万个免费共享牌组全部变成可用内容,零内容运营;与「$4.99 vs AnkiMobile $24.99」楔子指向同一批用户(嫌 Anki 贵的人手里全是 .apkg)。
- **不做**:牌组社区(要服务端)、AI 生成卡片(要联网,砸零联网卖点)。

## 5. 定价与商店

- **定价**:免费(2 个牌组、无限卡片);一次性内购 **Pro $4.99 / ¥18** 解锁无限牌组。不做订阅。
- **分类**:Education(iOS+Play)。
- **关键词**:spaced repetition / flashcards offline / SRS / 间隔重复 / 记忆卡 / 背单词 离线 / no subscription。
- **商店标题**:记得 - 离线间隔重复记忆卡 / Remcard - Offline Spaced Repetition。
- **短描述**:建卡、复习、记住。FSRS 间隔重复算法,全程离线,数据只在你手机里。
- 完整双语文案见 `store/listing.md`。

## 6. 里程碑

| 节点 | 验收 |
|---|---|
| M1 代码完成 | flutter analyze 零 error + test 过(本机) |
| M2 CI 出包 | Actions 出 release APK/AAB |
| M3 真机验收 | 用户装机:建牌组→加卡→复习评分→到期调度 全流程 OK |
| M4 上架 | Play 内部测试轨 → 正式;iOS 排后(需 mac CI) |

## 7. 真机验收清单（G7，请照着点）

> 原第 6 节里程碑表的 M3 只有一行「全流程 OK」，不可执行。此节为 G7 要求的逐条清单。
> 每条只有两种结果：✅ 过 / ⛔ 挂（挂的写一句现象）。任一条 ⛔ 则本 app 不进 G8 上架。

1. **首启空状态**：不是一行冷字——有图标 + 引导 + 「新建牌组」入口。
2. **🔴 核心闭环（必验）**：建牌组 → 加 5 张卡 → 进入复习 → 四档评分各点一次 → 全部复习完有完成态，不卡死、不重复出同一张。
3. **🔴 FSRS 调度真的在算**：对同一张卡点「**重来**」→ 它应**本轮稍后再出现**,重练后到期在几天内；点「**简单**」→ 下次到期日应明显更远（新卡「良好」≈3 天、「简单」≈2 周,按钮下方的数字就是到期间隔,牌组页每张卡也能看到）。**这是本 app 的招牌，调度不对等于产品不成立。** 另验:设置 →「目标记忆保持率」拖到 80% 后,同一张新卡「良好」的预览间隔应变长(≈7 天);拖回 90% 恢复。
4. **跨天到期**：今天复习完 → **明天再打开**（或临时改系统日期到明天）→ 应出现今天该到期的那批卡，数量对得上。
5. **免费门**：免费可建 **2 个**牌组、卡片无限；建**第 3 个**牌组时被挡并弹购买页。
6. **真内购全流程**：购买 → 解锁无限牌组 → **卸载重装** → 「恢复购买」→ 仍是 Pro。价格是商店下发的本地价，不是写死的 ¥18。
   - ⚠️ 本 app 用的是历史遗留的裸商品 ID `pro_unlock`（其余 app 已改成 `<applicationId>.pro_unlock`），两店保持不变——验收时确认**商店后台建的商品 ID 与代码一致**，否则购买会直接失败。
7. **数据不丢**：杀进程重开 → 牌组、卡片、复习进度全在。
8. **深浅色**：两套各看一遍牌组列表/复习页/统计，评分按钮配色在深色下不刺眼。

### 🔴 本次验收要额外拍板的一件事（上架阻塞）

- **手机端直接导入牌组（不依赖桌面/网页）目前没做。** 09-01 读 `AnkiMobile` 最近 100 条评论发现，差评第二密集的一类不是 UI 而是「**离不开电脑**」（8 条独立原话，如「Must download desktop app to use shared decks」「it is impossible to import downloaded cards on iPhone」）。楔子须补上这条可验证承诺，**功能不具备则先补功能再上架**。
- **这是六个待验收 app 里唯一一条可能要先写代码的阻塞。** 验收时请判断：**先补 CSV/apkg 导入再上架**，还是**先上架、导入放 v1.1**。

## 2026-09-02 审计修复轮(G5 审计 → 修复 → G5 复审 → 双平台出包)

> 用户当日全权委托(「用你的判断修到功能强/好用/无 bug/界面美/能收费,push 到 TestFlight,我验收」)。首轮五维审计 `audit/2026-09-02.md`,复审 `audit/2026-09-02-reaudit.md`。壳层同日改动(七个 app 共享):内购反馈挂到 `MaterialApp.builder`(任意页面可见,恢复无记录也有提示,iOS 文案不再写 Google Play)、`core/json_file_store.dart` 原子存盘、`core/day_change.dart` 跨零点/回前台刷新、iOS `InfoPlist.strings` 中文显示名。出包结果与真机验收状态以 BACKLOG「工厂复核:2026-09-02」条为准。

**本 app 修了什么**:R1 存盘原子化 + load 前禁写 + 损坏文件保留;手机端导入 CSV/TSV/.apkg(cloze、UTF-16、新版 zstd 格式明确拒绝并指路;33 单测);「重来」当轮再出且重练不再二次扣 ease;四档按钮显示各自的下次间隔,牌组页每张卡显示到期;免费门改付费墙(商店价 + 恢复);编辑器漏栏不再丢字;跨零点刷新;导入进度框不可被返回键关掉(否则会连根路由一起 pop)。
**仍开**:🟡 导入全程在 UI isolate(大包会冻一下)、按扩展名判格式、导入卡全部当天到期(Y8)。
**iOS 验收补充**:① 中文 iPhone 桌面名应显示「记得」;② 从「文件」app 选一个 .apkg 导入成功;③ TestFlight 沙盒购买 → 卸载重装 → 恢复购买。

## FSRS(2026-09-05,v1.2.0,用户当日批准)

> 目的:补楔子第 ④ 要素——「FSRS 算法,比传统 SM-2 少复习 20–30%」。此前记忆内核与 SM-2 系竞品同款,没有算法层差异。**代码已写完、analyze 零问题、63 测试全过;未 commit、未出包。**

### 算法(`lib/tool/fsrs.dart`,纯 Dart,零依赖)
- **模型**:FSRS-5(open-spaced-repetition 官方规范,MIT),默认参数向量 `w[0..18]` = `[0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046, 1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315, 2.9898, 0.51655, 0.6621]`(FSRS-5 公开默认值,未做个人参数优化——离线单机没有足够复习日志,先用默认)。
- **遗忘曲线** `R(t)=(1+19/81·t/S)^-0.5`;**下次间隔** `I = S/F·(r^-2 − 1)`,在 r=0.9 时 **I ≡ S**(这正是能无损迁移 SM-2 的关键);夹 `[1, 365]` 天。
- **状态**:每卡 `stability`(天)、`difficulty`(1..10)、`repetitions`(累计复习数,**不再归零**)、`lapses`、`lastReviewDay`;`dueDay` 保留。
- **四档评分**:UI 原本就是 4 键(重来/困难/良好/简单)→ 直接对应 FSRS Again/Hard/Good/Easy,`Rating` 枚举去掉了 SM-2 的 quality 字段。
- **首次评分**:S₀=w[0..3](0.40 / 1.18 / 3.17 / 15.69 天 → 新卡「良好」3 天、「简单」≈2 周)、D₀=w4−e^(w5·(G−1))+1。
- **复习**:记得 → `S'=S·(1+e^w8·(11−D)·S^-w9·(e^(w10·(1−R))−1)·[w15 困难]·[w16 简单])`;忘了 → `S'=min(S, w11·D^-w12·((S+1)^w13−1)·e^(w14·(1−R)))`;难度线性阻尼 + 向 D₀(Easy) 均值回归 w7,夹 1..10。
- **学习步(learning steps)**:app 以「天」为粒度,没有分钟级步长;沿用现有「重来 → 本轮稍后再出」机制当学习步。当轮重练那一次是**同日复习**,走 FSRS-5 短期记忆公式 `S'=S·e^(w17·(G−3+w18))`,不再上遗忘曲线,也**不重复计 lapse**。实测:新卡重来→重练后明天;成熟卡(间隔 38 天)重来→重练预览 困难 3 / 良好 5 / 简单 8 天。
- **fuzz**:FSRS 标准区间(≥2.5 天才 fuzz;<7 天 ±15%、<20 天 ±10%、以上 ±5%,下限 2 天、上限 365)。随机种子 = `hash(card.id, repetitions, lastReviewDay, today)`,**同一张卡同一天预览与真评结果一致**(按钮上的数字就是最终间隔),且同一随机数对四档单调应用,fuzz 后仍 困难 ≤ 良好 ≤ 简单。
- **目标保持率**:默认 0.90,设置页「目标记忆保持率」滑杆 0.80–0.95(步 1%),对话框实时显示「间隔约为 90% 时的 ×2.4 / ×0.46」。**免费,不进 Pro**:理由是它是算法本身的核心承诺(「少复习」),锁进 Pro 会让商店文案的差异化只对付费用户成立、审核面上也是「描述与免费版不符」;Pro 门维持「无限牌组 + 导入」不动,`showPaywall` 零改动。持久化在 `remcard.json` 顶层 `retention`(旧版本只读 `pro`/`decks`,忽略之)。
- **样例链**(默认参数、每次按时「良好」):3 → 12 → 40 → 109 → 277 → 封顶 ≈350(fuzz 削一点)。

### 迁移(`Flashcard.fromJson`,加载时转换,不改到期日)
| 旧文件(1.1.x,只有 SM-2 键) | 转换 |
|---|---|
| `intervalDays > 0` | `stability = intervalDays`(r=0.9 下 I≡S,零损)、`difficulty = 10 − (ease−1.3)·(10−D₀good)/1.2`(ease 1.3→10、2.5→5.28=FSRS 首评「良好」的 D₀、≥3.6→1;**不是** 2.5→1,否则所有普通卡被当成最简单、间隔爆涨)、`lastReviewDay = dueDay − intervalDays`、`repetitions` 为 0 的(SM-2 重练后归零的)补成 1 → 不是新卡 |
| `intervalDays == 0` | 仍是新卡(stability 0),到期日照旧 |
| 同时有 FSRS 键 | FSRS 键优先,SM-2 键忽略 |

**JSON 双写**:每张卡继续写 `ease`(由 difficulty 反推)/`intervalDays`/`repetitions`/`dueDay`,新增 `fsrs:1`/`stability`/`difficulty`/`lapses`/`lastReviewDay`。**1.1.x 读 1.2.0 写的文件仍能正常调度**(它按 SM-2 字段跑,只是丢掉 FSRS 键;再升回 1.2.0 时会从 SM-2 字段重新迁移一次)。**v1 不删旧键**;等所有在架版本都认 FSRS 后再考虑。

### 改动面
- 新增 `lib/tool/fsrs.dart`;`models.dart`(Flashcard 全部调度方法改签名 `(rating, today, fsrs)`、`isNew`、迁移);`store.dart`(`desiredRetention`/`scheduler`/持久化);`study_screen.dart`(预览走 FSRS、完成页文案);`deck_detail.dart` + `remcard_tool.dart`(`isNew` 取代 `repetitions==0`;设置页新增保持率滑杆;「间隔重复原理」页全文重写);`branding.dart`(about 文案 + 版本 1.2.0);`pubspec.yaml` 1.2.0+1;`store/listing.md`、`D:\noob\app\记得\appstore.md` 文案换 FSRS(措辞限于「Anki 也已默认采用」「公开数据上少 20–30%」)。
- 测试:`test/sm2_test.dart` → `test/card_schedule_test.dart`(同一批行为契约,期望值按算法调整:新卡良好 1 天→3 天、重来不再把 repetitions 归零);新增 `test/fsrs_test.dart` 27 条。

### 已知限制 / 未做
- 无个人参数优化(FSRS optimizer 要几百条复习日志 + 训练,单机离线不做);无分钟级学习步(日粒度);无「记忆保持率统计」页。
- 「重来」当轮再出仍是队尾一次,不做多步 relearning。

## 评价弹窗(G8b-7,2026-09-12,v1.2.1)

> 接入壳的原生商店评价提示(`lib/core/review_prompt.dart`,从 `shell/lib/core/review_prompt.dart` 原样复制,`JsonFileStore` 两边签名一致、零改动;依赖 `in_app_review ^2.0.9`)。规则由壳定:第 **3** 次完成核心动作时请求一次原生弹窗,之后 **90 天**冷却;系统自行决定是否真的显示(Apple 每年每 app 最多 3 次)。计数存 `review.json`,无网络。

- **触发事件**:**一次复习会话完成** —— 会话开始时快照的全部到期卡片(含「重来」回队尾的那几张)都评完分的那一刻。只从评分路径进入,牌组无到期卡直接落到完成页**不计**。
- **代码位置**:`lib/tool/study_screen.dart:83-89`(`_grade` 末尾,`_index >= _queue.length` 时 `unawaited(ReviewPrompt.noteCoreAction())`)。全 app 只此一处调用。
- **测试**:`test/review_prompt_test.dart` —— 用 `PathProviderPlatform` 假实现把 `review.json` 指到临时目录,`requestOverride` 计数:第 3 次触发、第 4 次不触发(冷却)。dev 依赖加了 `path_provider_platform_interface`。
- 同版:`pubspec.yaml` 1.2.0+1 → **1.2.1+1**,`branding.dart` 版本串同步;`store/listing.md` 补 1.2.1 更新说明。

## 术语表 / Glossary(10 语言,2026-12-09,工厂铁律 7)

用各语言间隔重复/记忆卡的惯用词(评分按钮与 Anki 各语言版一致)。App 内 `tr()`、权限说明、商店文案统一用下表。

| en | zh-Hans | zh-Hant | ja | ko | de | fr | es | pt-BR | it |
|---|---|---|---|---|---|---|---|---|---|
| Flashcards | 记忆卡 | 記憶卡 | 暗記カード | 암기 카드 | Karteikarten | Cartes mémoire | Tarjetas de memoria | Flashcards | Flashcard |
| Deck | 牌组 | 牌組 | デッキ | 덱 | Stapel | Paquet | Mazo | Baralho | Mazzo |
| Card | 卡片 | 卡片 | カード | 카드 | Karte | Carte | Tarjeta | Cartão | Carta |
| Front / Back | 正面 / 背面 | 正面 / 背面 | 表 / 裏 | 앞면 / 뒷면 | Vorderseite / Rückseite | Recto / Verso | Anverso / Reverso | Frente / Verso | Fronte / Retro |
| Review | 复习 | 複習 | 復習 | 복습 | Lernen / Wiederholung | Révision | Repaso | Revisão | Ripasso |
| Again / Hard / Good / Easy | 重来/困难/良好/简单 | 重來/困難/良好/簡單 | もう一度/難しい/正解/簡単 | 다시/어려움/알맞음/쉬움 | Nochmal/Schwer/Gut/Einfach | À revoir/Difficile/Correct/Facile | Otra vez/Difícil/Bien/Fácil | De novo/Difícil/Bom/Fácil | Ripeti/Difficile/Bene/Facile |
| Spaced repetition | 间隔重复 | 間隔重複 | 間隔反復 | 간격 반복 | Verteilte Wiederholung | Répétition espacée | Repetición espaciada | Repetição espaçada | Ripetizione dilazionata |
| Target retention | 目标记忆保持率 | 目標記憶保持率 | 目標保持率 | 목표 기억률 | Ziel-Behaltensrate | Rétention visée | Retención objetivo | Retenção desejada | Ritenzione obiettivo |
| Due | 到期/待复习 | 到期/待複習 | 復習 | 복습 예정 | fällig | à revoir | pendiente | para hoje / pendente | da ripassare |

实现:`lib/core/l10n.dart`(十语言 `tr()`、`AppLanguage`、`fmtDecimal`、`cjkFontFallback`);日期文字在 `lib/tool/dates.dart`(十语言星期/月份);示例牌组「世界首都」按语言给出(`home_screen.dart` `_sampleCapitals`)。
