# AutoSnore(鼾声记录)— PLAN

---

## 🔴🔴 上架硬阻塞(2026-08-22 新增,纪律 V)—— 不改名不能提交

**`AutoSnore` 这个名字已被在位者占用,且是同品类、同变现、同价位。**

| | 在位者 | 本 app |
|---|---|---|
| 名称 | **`AutoSnore: Snoring Recorder`**(Tantsissa)/ CN **`AutoSnore: 鼾声记录器`** | **`AutoSnore`** |
| 定位 | 离线鼾声记录 | 离线鼾声记录 |
| 变现 | **$4.99 / ¥38 一次买断** | $2.99~4.99 一次买断 |
| 商店表现 | 美区付费 **#44** · ★4.28 · **1,243 条**;中区付费 **#41** · ★4.32 · 356 条 | 未上架 |
| 上架日 | **2025-11-02** | — |

该在位者**从本流水线采集的第 1 日(2026-07-06,美区 #37 / 中区 #46)起就每天出现在我们自己的数据里**,比 07-18 入队早 12 天、比 07-27 落地早 21 天——它一直被当作本项的「付费实证」跟踪,而它的名字被直接用作了本 app 的名字。

**后果**:App Store Review Guideline **5.2.1 / 4.1(Copycats)拒审**;即便过审,ASO 上等于把 `snore recorder` 这个词的全部流量送给一个 ★4.28 / 1,243 条的在位者。

**必须在提交前完成**:
1. 改**显示名**(App Store Connect 的 App Name + 应用内显示名);
2. 改 **bundle id**;
3. 改 `store/` 下**全部标题、副标题、关键词**(不得含 "AutoSnore");
4. 重写 §1 差异化楔子——**当前楔子「云端订阅+上传 vs 一次买断+不上传」已被该在位者逐字覆盖**(它本身就是一次买断)。

## ⚠️ 2026-08-22 指数重估:56 → 51

纪律 S 主词实搜后:付费 17→**19**/25(US「snoring recorder」付费 4 支、价格带 $4.99~$23.99;CN「鼾声」付费 5 支、`AutoSleep` ¥38/43,126 条)、缺口 8→**2**/15(楔子被同名在位者逐字覆盖;主词付费按纪律 T **零离散**;免费侧 `ShutEye` 349,163 ★4.76 / `SleepWatch` 328,455)、信号 17→16(条款触发)。

**⚠️ 按今日的缺口 2/15,本项当初过不了 CLAUDE.md 的取题硬门(缺口 ≥5/15)。** 已开发完成,按「不追溯」不撤销、不重做,但**价值预估须整体下调**。

---


> 由 3 天工厂 `app-factory-3d` 于 2026-07-27 落地。BACKLOG 队列 #7(指数 59)。
> 一句话定位:**整夜离线记录你的打鼾与夜间响声,数据永不出手机的睡眠录音本。**

## 0. 取题说明(为何是 AutoSnore 而非 BACKLOG 建议的 Orbit)

BACKLOG 2026-07-27 决策门叙述建议本轮取 **#9 Orbit**,但 Orbit 的**付费验证仅 14/25**(自身商店付费面未验证,邻域旁证「不加分」),**低于 CLAUDE.md 硬性标准的 15/25 下限**——「自动流水线只取『缺口 ≥5/15 且付费验证 ≥15/25』」。按硬性标准复核 ⚪排队各项:

| 项 | 缺口 | 付费 | 是否过硬门 |
|---|---|---|---|
| #5 胶片相机 | 0/15 ✗ | 25/25 | ✗(且审美活,明令不入自动流水线)|
| **#7 AutoSnore** | **8/15 ✓** | **17/25 ✓** | **✓ 唯一同时过双门的排队项** |
| #9 Orbit | 8/15 ✓ | 14/25 ✗ | ✗ |
| #10 Swing Trace | 3/15 ✗ | 20/25 | ✗ |
| #11 照片恢复 | 0/15 ✗ | 12/25 ✗ | ✗ |

硬性标准 OVERRIDE 决策门叙述,故本轮取 **AutoSnore**(缺口 8/15、付费 17/25,同族 AutoSleep 美区 #14 / 中区 #16 长青为硬旁证)。技术上 AutoSnore **阻塞低于同源的 echo-jot**:只需能量/事件检测,无需端侧 ASR 大模型、无联网下模型阻塞,可纯本地落地。

## 1. 差异化楔子(G2 必填:用户为什么选我而不是竞品)

> **「云端鼾声 app 要把你整夜的睡眠录音上传到服务器换订阅费;AutoSnore 在手机上直接分析,连网络权限都没有,一次买断、永不上传。」**

竞品(SnoreLab / Sleep Cycle / SnoreClock 等)几乎全是**订阅制 + 云同步**:麦克风整夜录你,音频/趋势要上传或锁在账号里,退订即失去历史。AutoSnore 的三重楔子:①**零联网**(manifest 剥离 INTERNET,可验证)②**一次买断**(无订阅疲劳)③**录音数据不出机**(v1 甚至不落地音频文件,只在设备上算响度事件)。睡眠数据是最私密的数据之一,「不出机」对隐私敏感人群是一击必杀。

## 2. 招牌功能架构评审(G2:可靠性机制选型定死)

**招牌可靠性机制 = 「整夜持续采麦 + 稳定检测响声事件」。** clean-alarm 教训是选错了 Android 原语(通知调度冒充闹钟),本项必须先把原语钉死:

- **采麦原语(v1 定死):前台录音 + 保持屏幕常亮(`wakelock_plus`),不走后台服务。**
  - 录音会话期间 App **始终在前台**(专用录音页),屏幕常亮(息屏会触发系统后台限制/Doze,直接规避)。用户把手机放床头、接充电即可。这是白噪音/睡眠类 App 的成熟做法。
  - **明确不做**「锁屏后台采麦」:Android 10+ 后台麦克风受限、Android 14 需前台服务 microphone 类型 + 各家 ROM 省电策略会掐断——不可在无真机验证下承诺。后台服务版列入 **v1.1**(前台服务 `FOREGROUND_SERVICE_MICROPHONE`),不进 v1。
  - 屏幕常亮功耗提示:录音页自动压暗为近黑背景 + 文案提示插电,PLAN 真机清单里核对整夜续航。
- **音频不落地(v1 定死):`record` 的 `startStream`(PCM16 mono 16kHz)→ 每 ~200ms 计算 RMS→dBFS,只保留响度时间线,绝不写音频文件。** 隐私最强(录音真的不出机、连本地都不存)、footprint 极小(整夜只存几百个事件的元数据)。「回放你的鼾声」需存音频片段,列 v1.1(需真机验证后台/文件管理)。
- **检测逻辑纯 Dart、可单测**:`SnoreDetector` 吃 dBFS 采样流,维持自适应噪声基线(仅静默时更新的 EMA)+ 绝对地板 + 阈值 + 最短时长 + 合并间隔 → 吐 `SnoreEvent(起始/时长/峰值/均值 dB)`。聚合层算鼾声次数、鼾声占比、鼾声指数(次/小时)、最响事件、节律事件数(呼吸周期性)、0–100 鼾声评分。全部确定性,`flutter test` 覆盖。

## 3. 运行时权限流程评审(G2:禁止静默失败)

用到的唯一危险权限:**麦克风 `RECORD_AUDIO`**(经 `permission_handler`)。

- 点「开始记录」→ 显式 `Permission.microphone.request()`。
- **被拒**:录音不启动,页面显示可见提示「需要麦克风权限才能记录鼾声」+「重新授权」按钮,**不静默排程**。
- **永久拒绝**(`isPermanentlyDenied`):提示 + 「去系统设置」按钮 → `openAppSettings()`。
- 无网络权限、无通知权限(v1 不发通知,前台录音不需要)。

## 4. 功能清单(v1 只做核心)

**免费层(真可用)**:整夜记录、当晚晨间报告(时长/鼾声次数/鼾声指数/最响时刻/0–100 评分/整夜响度时间线图/事件列表)、灵敏度设置、**保留最近 3 晚**历史。
**Pro 一次买断解锁**:①无限历史留存 ②跨夜趋势图(鼾声指数走势)③CSV 导出(`share_plus`)。(2026-09-11 G8a:「两晚对比」「强调色主题」从未实现,文案已删,不再作为卖点)

## 5. 页面结构

- **首页 `HomeScreen`**:大「开始记录」按钮 + 上次晨间报告卡片 + 历史列表(免费仅 3 晚,末尾挂 Pro 引导)。
- **录音页 `RecordingScreen`**:近黑背景、实时声音表(当前 dB)、已录时长、实时鼾声计数、「停止」。屏幕常亮,插电提示。
- **报告页 `ReportScreen`**:摘要卡 + 评分表盘 + 整夜响度时间线(`CustomPainter`)+ 事件列表;Pro 显示趋势/导出入口。
- **趋势页 `TrendsScreen`(Pro)**:多夜鼾声指数柱状趋势。
- 设置项(注入壳设置页):灵敏度、Pro 解锁/恢复购买、鼾声记录原理说明。

## 6. 定价(G2)

- **免费 + Pro 一次性买断 `pro_unlock`**:**$3.99 / ¥18**。
- 阶梯:标准工具 $2.99–4.99;锚定 SnoreLab Premium ~$9.99/年订阅,以「一次买断 ≈ 半价」切入。禁广告(与隐私/干净卖点冲突)。
- ✅ Pro 走真 Play Billing(壳 `PurchaseService` + `in_app_purchase`,非消耗型商品 `pro_unlock`,设置页含「恢复购买」)。

## 7. 商店定位

- 分类:健康与健身 / 医疗(睡眠)。
- 关键词:snore recorder / snoring / sleep audio / 打鼾记录 / 鼾声 / 睡眠录音 / offline / 隐私。
- 详见 `store/listing.md`。

## 8. 真机验收清单(G7:用户照此逐条点)

1. **权限弹窗**:首次点「开始记录」弹麦克风授权;拒绝→有可见提示 + 「去系统设置」出口(点一次验证跳转)。
2. **核心功能**:安静环境录 1 分钟、故意在麦前发出几声「呼噜」→ 停止后报告里鼾声次数 > 0、时间线有峰、最响事件有值。
3. **传感器/采麦**:整夜(或长时段)录音——屏幕保持常亮不息屏、结束后时长与实际接近、App 未被系统杀。
4. **续航**:插电整夜记录,早晨电量/发热可接受(不插电场景在说明中提示)。
5. **边界**:全程静音房间 → 报告鼾声次数≈0 不误报;录音中途来电/切后台再回→ 会话状态正确(v1 允许中断即结束并保存已录部分)。
6. **Pro 门**:免费仅存 3 晚(第 4 晚后最旧被裁);解锁后无限 + 趋势/CSV 导出可用。

## 8b. G5 独立审计结论(2026-07-27)

独立审计通读全部代码,**无编译/安装/首启阻断**。三处「真机才暴露」问题,已处理:
- **R1 事件计时用采样时钟(已修)**:`record` 平台通道可能一次投递多窗口共享同一墙钟毫秒 → 1 秒鼾声算成 0ms 被 `minEventMs` 丢弃。改为按「已处理字节/采样率」推进音频时钟给检测器打时间戳(每窗恒 200ms),墙钟只用于 UI 显示。加单测覆盖。
- **R3 稳态噪音基线锁死(已修)**:风扇/空调整夜高于阈值时基线冻结、事件永不闭合 → 整夜一条假事件、评分 100。加 `maxEventMs=20s` 硬上限,超时强制闭合并把基线抬到当前电平重新校准。加单测「持续 60s 高声只出 1 条 ≤20s 事件」。
- **R2 离开前台即结束(设计限制,已诚实标注)**:v1 无后台服务,`paused` 即停并保存,标 `endedEarly` → 报告顶部显示「记录提前结束、仅覆盖到此」横幅,不谎报整夜。真正后台采麦是 v1.1 前台服务工程。
- 附带修:一坏记录不再清空全部历史(逐条解析跳过)、灵敏度滑杆改 `onChangeEnd` 落盘(去写风暴)、CSV 导出失败弹提示、`dispose` 先清理再释放录音器。

## 9. 已知限制 / v1.1 路线

- v1 仅前台常亮采麦(需 App 开着 + 屏幕亮);**锁屏后台采麦(前台服务 microphone 类型)= v1.1**。
- v1 不保存音频片段;**「回放你的鼾声」音频片段 = v1.1**(需真机验证后台文件写入与体积管理)。
- 响度事件检测对「打鼾 vs 其它响声(风扇/伴侣/交通)」用节律性(呼吸周期)辅助区分,非医疗级;文案不作医疗承诺。

## 2026-09-02 审计修复轮(G5 审计 → 修复 → G5 复审 → 双平台出包)

> 用户当日全权委托(「用你的判断修到功能强/好用/无 bug/界面美/能收费,push 到 TestFlight,我验收」)。首轮五维审计 `audit/2026-09-02.md`,复审 `audit/2026-09-02-reaudit.md`。壳层同日改动(七个 app 共享):内购反馈挂到 `MaterialApp.builder`(任意页面可见,恢复无记录也有提示,iOS 文案不再写 Google Play)、`core/json_file_store.dart` 原子存盘、`core/day_change.dart` 跨零点/回前台刷新、iOS `InfoPlist.strings` 中文显示名。出包结果与真机验收状态以 BACKLOG「工厂复核:2026-09-02」条为准。

**本 app 修了什么**:R-1 权限宏(改由 CI 环境变量 + plist key 在 SPM 下开启,Podfile 已删);R-2 Android 不申请音频焦点、iOS 打断后自动恢复,失速看门狗 5 s 无音频即尝试恢复并把空洞记入 `interruptedMs`,报告显示「有 N 分钟麦克风没有收到声音」;R-3 停止须确认(单击/返回都弹确认);每分钟检查点写独立小文件,崩溃后下次启动找回并标「提前结束」;睡前简报一次性;iOS `UIBackgroundModes audio` 可锁屏录音、iOS 不再常亮;Pro-before-load 守卫顺序修正。
**仍开**:🟠 O-4 音频时钟无墙钟校验、O-5 灵敏度在安静卧室失效、O-8 「安静一夜 / 短测试 / 被打断」评分都是 0;N-2 静音抢麦(Android 10+)不可见;**App Review 备注须说明后台音频用途**(整夜采麦);`listenedMs` 未接入指数分母。
**iOS 验收补充**:① 开始记录后**锁屏**,10 分钟后解锁 → 计时在走、事件在增(后台录音);② 记录中来一个电话 → 挂断后自动恢复,报告出现「被打断 N 分钟」横幅;③ 通知铃声不应让录音停止。

## 评价弹窗(G8b-7)
- **触发事件**:一夜记录结束并生成晨间报告 —— `_finish()` 里 `controller.stop()` 返回有效 session(时长 > 500 ms)且 `store.addSession(s)` 已落盘之后;太短/无效的记录走 `clearInProgress()` 不计数。
- **位置**:`lib/tool/recording_screen.dart:127` `_finish()` 内 `widget.store.addSession(s)` 之后 `unawaited(ReviewPrompt.noteCoreAction())`,随后 `_goReport()` 进晨间报告。
- **实现**:`lib/core/review_prompt.dart` 原样自壳拷贝(第 3 次核心操作触发、90 天冷却、状态在 `review.json`);依赖 `in_app_review: ^2.0.9`;iOS 无需权限/Info.plist,仓库仍走 SPM 无 Podfile。
- **测试**:`test/review_prompt_test.dart` 用 `requestOverride` 注入计数器,验证第 3 次触发一次、第 4 次不触发。

## 多语言(铁律 7,2026-12-09)

App 内全部文字、权限说明、显示名、商店文案覆盖 10 种语言:en(源)、zh-Hans、zh-Hant、ja、ko、de、fr、es、pt-BR、it。实现是 `lib/core/l10n.dart` 的内联 `tr(zh:, en:, zht:, ja:, ko:, de:, fr:, es:, pt:, it:)`;设置页第一行可切换,立即生效。App 名各语言都保持英文 AutoSnore。日期、小数点(de/fr/es/pt/it 用逗号)、百分号(de/fr/es 前加不换行空格)由 `lib/tool/ui/format.dart` 按当前语言输出;CSV 导出保持机器格式(点号小数)。

术语表(全 App 统一):

| en | zh-Hant | ja | ko | de | fr | es | pt-BR | it |
|---|---|---|---|---|---|---|---|---|
| snore event | 鼾聲事件 / 次 | いびき(回) | 코골이(회) | Schnarchereignis | épisode (de ronflement) | episodio (de ronquido) | episódio (de ronco) | episodio (di russamento) |
| snore score | 鼾聲評分 | いびきスコア | 코골이 점수 | Schnarchwert | score de ronflement | puntuación de ronquido | pontuação de ronco | punteggio russamento |
| snore index | 鼾聲指數 | いびき指数 | 코골이 지수 | Schnarchindex | indice de ronflement | índice de ronquido | índice de ronco | indice di russamento |
| morning report | 晨間報告 | 朝のレポート | 아침 리포트 | Morgenbericht | rapport du matin | informe matutino | relatório da manhã | report del mattino |
| night-to-night trends | 跨夜趨勢 | 夜ごとの推移 | 밤별 추이 | Verlauf über Nächte | tendances nuit après nuit | tendencias entre noches | tendências entre noites | andamento notte per notte |
| time listened | 實際收音時長 | 収音時間 | 측정 시간 | erfasste Zeit | durée d’écoute | tiempo de escucha | tempo de escuta | tempo di ascolto |
| sensitivity | 靈敏度 | 感度 | 감도 | Empfindlichkeit | sensibilité | sensibilidad | sensibilidade | sensibilità |
| recording (a night) | 記錄 | 記録 | 기록 | Aufzeichnung | enregistrement | registro | registro | registrazione |

不写医疗用语:任何语言都不出现 apnea / 呼吸暂停 / 诊断承诺,只保留「不是医疗诊断」的免责句。
