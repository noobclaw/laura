# 二期:选题 → 成品 App 流水线

从日报选题到可上架 APK/AAB 的标准流程。原则:**壳不动、只换芯**——所有 app 共用一个壳工程,每个新 app 只替换 `lib/tool/` 里的工具模块和品牌资源。

## ⭐ 工厂标准作业流程 SOP(2026-07-26 定版,每轮工厂逐条执行、缺一不可)

> 背景:干净闹钟真机验收失败(不响)暴露「analyze+test 过 ≠ 能用」;本 SOP 把质量关卡全部机器化/成文化。**顺序执行,每关不过不得进下一关。**

**执行版**:本 SOP 的逐关检查清单与模板在 `.claude/skills/tool-app-factory/`(2026-11-25 起每轮工厂先加载它)。

**G0 之前先过「立项前挑刺关」**:选题能否开工以 [`kb/选题规矩/立项前挑刺关.md`](kb/选题规矩/立项前挑刺关.md)(规矩 1–5,选题标准全文在 CLAUDE.md)为准,没过的题不进本 SOP。

**G0 防撞车**:`git log --oneline --since="2.5 days ago" -- apps/`,近 2.5 天有新 app 提交则本轮跳过。

**G1 取题**:取 BACKLOG「⚪排队」指数最高项,**执行当日决策门备注**(跳取/退取规则)。硬性否决:①系统自带 app 可基本替代且无付费榜实证差异化;②缺口 <5/15 或付费验证 <15/25(只进观察池);③依赖服务端(2026-09-13 已解禁,见 CLAUDE.md 选题标准第 1 条)。
**G1b 取题复核(2026-09-25 起铁律,由来:TuneBench 09-05 先开工、09-06 才首次打分,当时缺口仅 2/15 已不过硬门)**:取到题后、写任何代码前,核对该 BACKLOG 条目三件事,任一不满足 → **不开工、退回日报**(条目标注「退回日报:<原因>」,本轮改取下一项;全部不满足则本轮空转并在汇报中说明):① **评分齐全**(四科 + 分发 + 热度/竞争,见 `kb/选题规矩/立项前挑刺关.md`);② **硬门全过**(缺口 ≥5/15 且付费 ≥15/25,分发不为 0);③ **评分日期距今 ≤14 天**。在做中的大型项后续里程碑(🟢在做)不受 ③ 约束。选题与打分归日报会话,工厂只复核、不替日报补评。

**G2 立项评审(写码前,写进 PLAN.md)**:
- **差异化楔子一句话**:「用户为什么选我而不是竞品X」——写不出来 = 退回换题。
- **招牌功能架构评审**:核心可靠性机制选型定死(闹钟=`setAlarmClock`/前台服务,非通知调度;桌面小组件=provider 端实时计算,非 Flutter 端烤死数值;相机=生命周期 resume 必须重建;后台任务=WorkManager/前台服务)。
- **权限流程评审**:每个危险权限(通知/相机/定位/麦克风)必须:显式请求 → 拒绝有可见提示 → 永久拒绝给「去系统设置」出口。**禁止静默失败。**
- **定价**(见「变现与定价标准」),写进 PLAN.md。
- **设计简报(2026-09-25 起)**:按 `kb/UIUX规矩.md` 5.2 填空式模板写进 PLAN.md「设计简报」一节(先调用 `impeccable` skill),并过 5.4 并排判定;简报不过不进 G3。

**G3 开发**:`node scripts/new_app.mjs` 克隆壳 → 实现 `lib/tool/`。强制:
- **视觉设计(2026-07-27 起铁律):UI 必须美,不只是能用。** 见下「视觉设计标准」。核心操作要有 hero 感,间距/层级/字阶/圆角/配色成体系,空状态有温度而非一行冷字,深浅色都好看,数据展示(图表/评分/表盘)干净不廉价。写码时就按标准做,别指望事后补;丑的实现到 G6b 会被打回重做。
- **多语言(2026-07-26 起铁律)**:所有用户可见字符串一律 `tr(zh:, en:)`(壳 `core/l10n.dart`,ja 可选),跟随系统语言、英文兜底;`MaterialApp` 带 `GlobalMaterialLocalizations.delegates`+`supportedLocales`;安卓桌面名走 `@string/app_name`(`values/`+`values-zh/` 分别填英文名/中文名,取自 store/listing.md);Branding 的 aboutText/privacyPolicy 双语。日志/JSON key/文件名不翻。
- **专属图标(2026-08-30 起铁律,用户拍板)**:每个新 app 必须有**贴近产品自身**的专属图标——产品功能符号 + 该 app seed 色渐变,1024px 源图写入 Android mipmap 5 档(48/72/96/144/192)+ iOS AppIcon.appiconset 全尺寸(iOS 侧去 alpha),顺手出 512px(Play 商店图标)与 1024×500(feature graphic)存 `store/`。**禁止用壳默认 Flutter 图标出包**(由来:08-30 装机验收发现 7 个已做 app 图标 md5 全同,G3「生成图标」从未真正执行过;同图标还加重 Apple 4.3 重复判定)。范本:2026-08-30 会话的 `icons.mjs`(SVG→sharp)。
- **iOS 平行检查(2026-09-02 起铁律,由来:首次 iPhone 装机验收撞上 3 个 iOS-only 故障,七 app 审计证实 G3/G5 此前只看 Android)**:凡 Android 侧做的每一项,iOS 侧必须有对应物并逐条核对——① 每个危险权限对应的 `NS*UsageDescription` 写进 `Info.plist`(缺 key iOS 不弹框、设置页不出开关、审核直接拒);② 用 `permission_handler` 的 app **不要**提交 `ios/Podfile`(见下一条 SPM 铁律);它的权限宏由该 app 自己的 `Info.plist` usage key 开启,所以 ① 写全 plist key 就等于开了宏,**多写会把不用的 handler 编进去、被 Apple 以 ITMS-90683 拒**;③ 显示名走 `CFBundleDisplayName` 英文默认 + `zh-Hans.lproj/InfoPlist.strings` 中文(对应 Android `values/`+`values-zh/`),**禁止用 Windows 工具直写中文进 plist**(echo-jot 曾被 GBK 双重编码成乱码一个月无人发现);④ platform channel 有 Kotlin 实现就必须有 Swift 实现,Dart 侧不得 `Platform.isAndroid` 短路;⑤ 招牌功能若依赖平台组件(小组件 / 前台服务 / 后台音频),iOS 对应物(WidgetKit / `UIBackgroundModes`)未做则 **iOS 不出包**,PLAN 明记;⑥ `share_plus` 在 iPad 必传 `sharePositionOrigin`,存相册须 `NSPhotoLibraryAddUsageDescription`;⑦ 罗盘 / 定位 / 相机的平台语义差异(磁北 vs 真北、机顶 vs 机背航向、heading −1 哨兵、1080p vs 2160p)写进 PLAN 并在代码里归一。G5 审计报告须单列「iOS 差异」一节。
- **iOS 插件走 Swift Package Manager,不要提交 `ios/Podfile`(2026-09-02 实测)**:CI 的 `flutter build ios --config-only` 不跑 `pod install`,仓里一旦有 Podfile,xcodebuild 就报「sandbox is not in sync with the Podfile.lock」直接挂(两个 app 各挂一轮)。`permission_handler` 的权限宏在 SPM 下由它的 `Package.swift` 从**环境变量**或 **app 的 `Info.plist` usage key** 自动开启——`build-ios.yml` **不设** `PERMISSION_*` 环境变量(全局设会把 handler 编进所有 app,09-03 autosnore 因此被拒),只靠各 app 的 plist key。
- **iOS 桌面小组件(WidgetKit)怎么加(2026-09-03 daycount 实做)**:没有 Xcode,扩展 target 靠 `scripts/add_widget_target.cjs` 直接改 `project.pbxproj`(固定 24 位 id,幂等)。要素:`ios/<Widget>/{X.swift,Info.plist,X.entitlements}`、`Runner/Runner.entitlements`(同一个 App Group)、Runner 加 `Embed Foundation Extensions` 拷贝阶段 + 依赖、扩展 config 的 `baseConfigurationReference` 只挂 `Generated.xcconfig`(挂 Debug/Release.xcconfig 会把 CocoaPods 的 Runner 插件链接进扩展)、`MARKETING_VERSION/CURRENT_PROJECT_VERSION` 用 `$(FLUTTER_BUILD_NAME)/$(FLUTTER_BUILD_NUMBER)` 保证与主 app 一致。Dart 侧 `HomeWidget.setAppGroupId` 后再 `saveWidgetData`,`updateWidget(iOSName: kind)`。`home_widget` 0.7 无 SPM,Flutter 会自动生成 Podfile 走 CocoaPods,仓里仍不提交 Podfile。**App Group 必须先在 developer.apple.com → Identifiers 手工注册,并在主 App ID 和扩展 App ID 上 Configure 选中**(云签名 `-allowProvisioningUpdates` 会自动建扩展的 App ID 和勾上 App Groups 能力,但不会创建/分配 group,归档报「Provisioning profile doesn’t match the entitlements file’s value for com.apple.security.application-groups」就是这个);之后重跑 CI 即可,profile 自动重生成。
- **付费入口必须先弹解锁页(2026-09-03 用户明确要求)**:每个 app 的每个免费额度门(设置页 Pro 行、额度用满、锁定功能)都要打开 `lib/tool/pro.dart` 的 `showProSheet(context, reason:)`(模板在 `shell/lib/tool/pro.dart`,范本 orbit):列出 Pro 加了什么、商店真实价格、一个「解锁」按钮、一个「恢复购买」;**禁止**任何入口直接 `PurchaseService.instance.buyPro()` 拉起苹果/Google 付款,也禁止用 SnackBar「请在设置中解锁」打发用户。G5 审计加一条:grep `buyPro(` 只允许出现在 pro.dart / paywall.dart 里。
- **iOS 只发 iPhone(`TARGETED_DEVICE_FAMILY = 1`,2026-09-03 起,shell 与七 app 已改)**:Flutter 默认 `"1,2"` 会让 App Store Connect 把 13 英寸 iPad 截图列为提审必填,而这些 app 从未按 iPad 布局设计过;拿 iPhone 截图拉伸/加边充数容易被 2.3.3 拒。新 app 从 shell 复制时保持 `= 1`。**首次提审清单(ASC,按顺序)**:App Information(副标题/分类/内容权利)→ 年龄分级 → App Privacy(隐私 URL + 「不收集数据」并 Publish)→ 定价(免费)+ 可用地区(不含中国大陆)→ 版本页(描述/关键词/支持 URL/版权/审核联系人,**取消勾选「Sign-in required」**,选 build,5 张 1284×2778 截图,Save)→ 内购(审核截图 1242×2688,Add for Review)→ 版本页 Add for Review 进同一个 Draft Submission → Submit for Review。
- **iOS「CI 绿 ≠ TestFlight 有包」(2026-09-03 实测三种情况)**:① Apple 上传后处理会因 **ITMS-90683**(二进制引用相册/相机/语音 API 而 plist 无 purpose string)静默失败,只能在 ASC → TestFlight → Build Uploads 点「Failed」看;新 app 若用 file_picker 须加 NSPhotoLibrary/NSCamera 两条。② altool 报错仍退出 0,`build-ios.yml` 已改成 grep 输出判失败;**新 app 上传前必须先在 ASC 建 app 记录**(bundle id 由云签名自动注册)。③ 内部测试员每个 app 都要接受一次邀请邮件,组要勾「自动分发」。
- 零联网默认:`tools:node="remove"` 剥 INTERNET;确需网络单独立项说明。
- 免费层必须真可用(核心功能+数量上限),Pro 解锁「无限+进阶」;禁广告 SDK。

**G4 本地验收**:`flutter analyze` 零 issue + `flutter test` 全过(PUB_CACHE=D:\dev\pub-cache;严禁本机 flutter build)。

**G5 独立审计**:请独立审计 agent 通读全部代码,按「**装到真机上什么会坏**」出报告(权限流/生命周期/持久化/边界值/Pro 门);修完复审才过关。

**G6 出包+机器冒烟**:push → `gh workflow run build-app.yml -f app=apps/<name>` → **smoke-test job 必须绿**(模拟器装包→启动→30s 验活→扫 FATAL EXCEPTION→截屏);冒烟逻辑在 `scripts/ci_smoke.sh`(emulator-runner 逐行 sh -c,workflow 里只准一行调用)。**下载 smoke 截屏亲眼确认 UI 真渲染**,不许只看绿勾。

**G6b 视觉美观二次 check(2026-07-27 加,铁律)**:渲染 ≠ 美。出包后**必须做第二次「好不好看」评审**——**下载 smoke 截屏**(至少覆盖首页/核心操作屏)用 `kb/UIUX规矩.md` 5.3 百分制打分表(≥75 分且无否决项 V1–V9)**逐条打分**,输入含 G4 渲染的 8 张图与 5.4 并排拼图,并**通读各页 UI 源码**评审冒烟没截到的屏(报告/详情/图表等)。**建议请独立设计评审 agent** 出「美不美 + 具体改哪」报告(独立视角,像 G5 代码审计一样)。**丑/廉价/不一致/拥挤/空洞就打回 G3 改,改完重出包重看 G6b,直到 UI 过关**。评审要点见下。**未过 G6b 不得进 G7 记「已做」。**

**G7 记账与用语纪律**:BACKLOG 状态流转 ⚪→✅已做;**过冒烟只准写「待真机验收」,用户真机核心功能验过才准写「待上架」**;真机验收失败标 ⛔ 附根因,重做前不上架。PLAN.md 附「真机验收清单」(权限弹窗/核心功能/传感器/边界各 1 行,给用户照着点)。

**G8e 功能实测(2026-12-08 起铁律,用户原话「所有的工具 每個一個功能 全部真是用子代理測試一下」「寫到你app上架之前的要求裏」)**:出包(含 TestFlight)与送审之前,**每个 App 的每一个功能**都由**独立子代理**在 iOS 模拟器上按用户操作跑完,并**打开产物核对**(文件尺寸/格式/EXIF/内容、重启后的持久化状态、数字与独立计算一致),同时核对结果页的说法与实际做的事一致(只有压缩/缩放类才能说「省下多少」)。测试写在 `integration_test/features_e2e_test.dart`,逐项打印 PASS/FAIL,`store-shots.yml -f target=features_e2e_test.dart` 跑 en、zh 各一轮,每个结果页截屏由子代理逐张亲眼看。全部 PASS 才过关,运行编号写进 G8a 审计报告。由来:12-08 PicWorks「裁剪与旋转」结果页写「省下 X MB −60%」,用户以为被压缩了;此前测试只验证了页面能打开和压缩一条流程,其余工具从未跑到底看输出。**未过 G8e 不得出包、不得送审。**

**G8a 提审前审计(2026-09-05 起铁律,用户原话「每次新开发的app都务必记得提审前审计代码」)**:G5 是开发时的审计,G8a 是**提交商店前**再做一轮,两者不能互相代替(由来:09-04 对五个「已备好提审」的 app 复审仍抓出会被苹果直接拒的问题——iOS 文案里提 Android(2.3.10)、付费页卖不存在的「两晚对比」(3.1.1)、权限说明写「本 app 不用相机」、PDF 中文全是方框、耳机断开麦克风静默死掉;analyze/test 全绿并不能发现这些)。做法:每个 app 派一个**只读**审计 agent,按 8 个面出报告(P0 拒审/崩溃/死路,P1 用户可见,P2 打磨):① 购买流(每个免费门都走 `showProSheet`,`grep buyPro(` 只在 purchase.dart/pro.dart,恢复购买可达,Pro 持久化,USD 兜底价);② iOS(每个 NS*UsageDescription 存在且**说明用途**、中英本地化;`TARGETED_DEVICE_FAMILY=1`;不必要的 UIBackgroundModes;横屏是否锁;插件在 iOS 的行为差异);③ Android(权限声明、前台服务、永久拒绝出口);④ 语言(全部 `tr()`、无无效语言选项、不擅自跟随系统语言);⑤ 错误可见(存盘/导入/权限失败必须有具体原因的提示,禁静默 catch);⑥ 数据安全(零联网、升级兼容、原子写);⑦ 崩溃项(空列表、双击、边界日期、超长文本、后台/前台);⑧ **商店文案 vs 实现**(appstore.md / listing.md / ASC 内购描述里的每一条卖点都要真的存在并可达;不要提别的平台名)。修完 P0/P1 → G4 重跑 → 重新出包 → 才允许提交。定时提审任务(laura-appstore-batch*)和工厂任务都要执行这一关。**(2026-09-12 用户原话「审计代码再打包啊」)任何批量改造 / 重构 / 视觉改版,在出包(含 TestFlight)之前必须重跑一轮 G8a —— 出包不等于提审,但一个没审过的包传到 TestFlight 就是在让用户替你测崩溃。09-12 视觉改造 8 个 app 先出包后审计,是反例。**

**G8 上架(节奏独立)**:每周 1-2 个防商店反垃圾;上架前必须:真机验收通过 + **本地 Pro 占位换成真内购**(见下)+ release keystore 签名。

## 参考保真审计(2026-09-12 定版,用户原话「参考github项目做出来的app有没有好好阅读github的代码和原理以及逻辑,做到逻辑像素模仿」;记为 **G8c**,G8a 之后、G8b 之前执行)

**由来**:09-12 复盘发现 astropile 的三个指定参考(OpenSkyStacker / astra_lite / als)一个都没读过,配准算法是自己推的;echo-jot 的「参考实现分析」节是拍脑袋写的。09-05 定的「读核心代码 → 写自己的规格 → 按规格重写」在工厂里没有被强制执行。

**规则**:凡 BACKLOG 条目带 `[GH:owner/repo]`、或 PLAN.md「参考实现分析」节列了仓库的 app,提审前必须过这一关:
1. **原仓在本机**:`D:\toolapp\_ref\<repo>`(`git clone --depth 1`),没有的先 clone。许可证按 CLAUDE.md 选题标准:permissive 可对照移植 + 署名;copyleft 只读、只写规格、按规格重写,**不得复制任何一行**。
2. **核心函数清单**:从原仓入口顺着调用链把「核心算法」拆成函数级清单,每条写:函数名 / 输入 / 输出 / 关键常量 / 边界处理 / 数值精度(float32 还是 double、是否 clamp、是否归一化)。写进 `apps/<app>/REFERENCE.md`。
3. **逐条对照**:对每条标「**一致** / **有意偏离**(写理由) / **漏掉**」,并给出我方实现的文件:行号。「有意偏离」必须是产品理由(手机内存、无网络、UI),不能是「没看到」。
4. **补齐漏掉的**:漏掉的按原仓规格实现,加**对照测试**:同一输入,原仓算法的期望输出(可以是从原仓测试用例/样例数据抄来的数字)== 我方输出(容差写明)。
5. **报告**:REFERENCE.md 顶部一张表:函数数 / 一致 / 有意偏离 / 漏掉→已补 / 剩余;剩余 > 0 不得提审。
6. **署名**:permissive 参考在「关于」页与 listing 署名;copyleft 参考在 REFERENCE.md 明记「仅按规格重写,未复制代码与资源」。

## ASO 与自然增长标准(2026-09-12 定版,用户原话「每个app的aso都要做」;G8a 后、提审前执行,记为 **G8b**)

**目标:自然下载量。** 三层,每层有可量化动作,缺一层不得提审:

**第一层 · 能被搜到(元数据,我做)**
1. **主词枚举先行**:每个 app 用 iTunes Search API 实打美区 10–15 个「用户真会打的词」,记录每个词的命中数 / 付费在位者数 / 头部评价量,产物写进 `apps/<app>/store/aso.md`。选词判据:头部评价 < 5,000 条的词主攻;10 万+ 条的词放弃;竞品名只进关键词字段不进标题。
2. **三件套各司其职**:标题(≤30)= **主词优先 + 品牌**(用户 09-12 原话「不要老怕重名,就是要抢占一些词作为名字,但又不完全重复」)。**唯一硬规则:不得与在架 app 逐字相同**;名字里带在位者也在用的主词是目的,不是问题 —— 标题是权重最高的关键词字段,`Snore Recorder & Sleep Log – AutoSnore` 比 `AutoSnore: Offline Snore Log` 抢得到更多流量。此前(09-10/09-11)把「前缀同名」当阻塞的口径作废,改名只在逐字相同或商标风险时才做;副标题(≤30)= 第二主词 + 楔子;关键词(≤100,逗号无空格)= 长尾 + 竞品名,**不重复标题/副标题已含的词**(苹果自动合并,重复是浪费额度)。全部英文优先,zh-Hans 本地化另填一套中文词。
3. **每周复测**:固定 4 个主词,每周实打一次排位记进 aso.md;改元数据后 7–10 天才看结果(索引延迟实测 5–9 天)。

**第二层 · 搜到后被点(转化,我做 + 用户截图)**
4. **首图即广告位**:搜索结果只露前 3 张截图且不点进去。第 1 张必须是「大字标题 + 一句楔子 + 界面」,第 2–3 张各一个核心功能。截图文案中英各一套。
5. **图标 60px 可辨**(视觉标准 9)。
6. **描述前 3 行**决定「更多」是否被点:第一句就是楔子,不写「欢迎使用」。

**第三层 · 装了后帮你拉新(留存与评价,壳内置)**
7. **应用内评价弹窗**:壳内置 `in_app_review`,在用户完成第 3 次核心操作(叠加成功 / 导出 PDF / 复习完一轮…)后调 `requestReview()`,每 90 天最多一次,不自己画弹窗、不诱导。每个 app 在 PLAN.md 写明「第 3 次核心操作」是哪个事件。
8. **分享产物带回链**:凡是能导出/分享的产物(照片水印、PDF 页脚、CSV 头、分享文案)带一句 `Made with <App> — <短链>`,免费层默认带、Pro 可关。
9. **首批评价须用户去找**:0 评价的 app 关键词索引权重极低(Orbit 实测:改英文名 8 天,全名可搜、通用词全灭)。上架首周目标 ≥5 条 ★4.5+,这是唯一我做不了的动作。
10. **Apple Search Ads 小预算(可选,用户开)**:每 app 每天 $2–5 投自己的主词撬动索引;两周后看自然排位有没有跟着动,没动就停。

**记账**:每个 app 的 aso.md 顶部一张表:主词 / 当前排位 / 上次测量日;BACKLOG 每周记一次「可发现性」读数。

## 视觉设计标准(2026-07-27 定版,G3 照做 / G6b 照查)

**原则:每个 App 都要看起来像「用心做的独立精品」,不是「能跑的 demo」。** UI 不美的直接打回,和功能不成立同罪。评审 rubric(G6b 逐条,任一不及格即打回):

**1–8(2026-09-25 改,用户拍板「以后风格按 skill 走」):界面、交互、动效的具体规矩全部以 [`kb/UIUX规矩.md`](kb/UIUX规矩.md) 为准**(诊断、art direction 决策表、结构硬规则、禁用清单、交互 F1–F16、动效 token、设计简报模板、G6b 百分制打分表与否决项 V1–V9、与已有 app 并排判定)。原 1–8 条(层级/配色/字阶/形状/空状态/hero/数据可视化/一致性)的口径本身就是在教套模板(「大按钮+渐变+图标背景」「图标+一句引导」),作废。**风格由已安装的设计 skill 驱动**:G2 写设计简报前、G3 写界面时、G6b 评审时,必须调用 `impeccable`(总纲,含 `reference/ios.md`、`craft-floor.md`、`animate.md`、`audit.native.md`)、`emil-design-eng` 与 `apple-design`(动效与手感)、`flutter-design-system-structure` / `flutter-accessibility-as-code` / `flutter-motion-and-haptics` / `flutter-ui-states-and-feedback` / `flutter-i18n-rtl-l10n`(Flutter 落地);skill 与本文件冲突时,零联网、iPhone-only、中英双语、竖屏这几条约束以本文件为准(如 Flutter-Skills 的「不锁方向」「Riverpod/Drift」不采用),其余以 skill 为准。**壳已改(09-25)**:壳首页不再自带 AppBar 和齿轮,`buildHome` 自己负责整个首屏并用 `openSettings(context)`(`core/shell_nav.dart`)放设置入口;iOS 转场恢复 Cupertino(边缘右滑返回)。
9. **Logo 必须好看(2026-09-11 用户原话「logo做好看点」)**:图标是用户在商店里看到的第一个像素。要求:贴产品功能、有主题色、有轮廓感、缩到 60px 仍能认出来;禁止壳默认图标、禁止纯文字、禁止一坨渐变加个 emoji。G6b 把 1024 图标缩到 60/120 两档看一眼,认不出是什么的打回。
10. **UX 要有交互与动效(2026-09-11 用户原话「ux做好看点 给点交互 动效啥的」)**:静态页面 = 不及格。每个 app 至少:① hero 操作有按压反馈与状态过渡(开始/进行中/完成);② 列表增删有 `AnimatedList`/`AnimatedSwitcher` 级别的进出场,不是硬刷新;③ 关键数字(评分/进度/倒计时)用 `TweenAnimationBuilder` 滚动到位,不是瞬间跳变;④ 页面切换用 Material 3 的共享轴或淡入,不用默认硬切。微交互要克制(150–300ms、standard easing)。**但 2026-09-12 用户追加「做的更加酷炫点」:每个 app 必须另有一个 signature 炫技场景** —— 首屏或核心操作屏上一处让人「哇」的自绘动画(星野闪烁与流星 / 呼吸波形 / 像素逐块变清晰 / 表盘指针带惯性 / 六格工具板依次翻起 / 快门闪光与光圈收放 / 倒计时数字翻牌 / 声波随音量起伏),用 `AnimationController` + `CustomPainter` 或 `TweenAnimationBuilder` 做,60fps、可在低端机上跑、可随「减少动态效果」系统设置降级。**没有 signature 场景的 app 在 G6b 直接打回。**
11. **每个 app 必须有英语区内容(2026-09-11 用户原话「每个都要英语区的内容」)**:09-09/09-10 两个 app 带着中文名和中文描述上美区的教训升成的铁律。工厂 G3 起就必须同时产出:英文显示名(`CFBundleDisplayName` 默认英文,且在美区枚举过零同名)、`store/listing.md` 的完整 English 段(标题 ≤30 / 副标题 ≤30 / 关键词 ≤100 含空格计数 / 长描述 / What's New)、app 内全部 `tr(zh:, en:)` 双份、英文截图文案。**没有英文段的 listing.md 不得进 G8a;ASC 建记录一律 Primary Language = English (U.S.)。**
13. **色相分配表(2026-09-12 定,新 app 取题时先查表,不许撞已占用带 ±20°)**:daycount 红 1° / tunekit 胡桃木 20°(低饱和) / goldenscout 橙 37° / picbox 青柠 88° / fieldstamp 森林绿 122° / remcard 蓝绿 174° / orbit 蓝 223° / echo-jot 紫罗兰 258° / autosnore 李子紫 290° / photolift 玫红 335° / astropile 银灰(中性,墨蓝底)。新 app 从空档里取:黄 50–65°、青 190–210°、品红 310–325°、或第二个中性(石墨)。
12. **不许长得都一样(2026-09-11 用户原话「不要每个app都长得太相似」)**:壳的 `buildAppTheme` 只是起点,不是终点。每个 app 必须有自己的 art direction:自己的 seed 色系(不与已有 app 撞同一色相带)、自己的 hero 形态(不是又一个「大圆按钮居中」)、自己的图形语言(至少一处自绘:表盘 / 波形 / 星图 / 时间轴 / 指板…)。G6b 把新 app 首屏和已有 app 首屏并排看,分不出是哪个的打回。

> 现实约束:CI 冒烟只截「启动屏」,故**首页/核心屏的美观是硬指标**(必被截到);冒烟截不到的屏(报告/详情/趋势)按源码评审 + 必要时本地 `flutter run` 驱动截图补看。**别用「冒烟只截首页」当借口放过其它屏。**

> **起点已抬高(2026-07-27)**:壳 `shell/lib/core/app_theme.dart` 现提供 `buildAppTheme(brightness)`(扁平填充卡/圆角 20/数字等宽+加粗字阶),new_app 出来的 app 默认就用它——**主题这层不再是零分起点**。但主题只解决「不丑」,rubric 的 hero/空状态/数据可视化/art direction 仍要**每个 app 自己 bespoke**(见 apps/autosnore 的 app_theme+渐变 hero+自绘表盘为范例)。历史 6 个 app 已于 2026-07-27 逐个 retrofit 到此标准(clean-alarm 搁置除外)。

## 变现与定价标准(2026-07-26 定版)

- **模式**:默认「免费+Pro 一次性买断」;B 端搜索转化型(如 FieldStamp)可用纯付费下载(零代码,Console 定价);**禁广告**(与隐私/干净卖点冲突)。
- **定价阶梯**:练手/填充 $0.99-1.99;标准工具 $2.99-4.99;B 端刚需 $5.99-9.99。锚定法:**对标头部竞品价的 1/3~1/2 切入**(AnkiMobile $29.99→Remcard $4.99;PhotoPills $10.99→GoldenScout $3.99)。中区价取 ¥ 整数(6/12/18/28)。上架 3 个月按转化复盘调价。
- **支付接入(Play)**:数字商品**必须走 Google Play Billing**(商店政策强制,不得接支付宝/微信/Stripe);Flutter 用官方 `in_app_purchase` 插件,产品为 non-consumable;**商品 ID(2026-08-31 修订):App Store 的商品 ID 是全账号唯一的(Play 才是按 app 隔离),故每个 app 必须用 `<applicationId>.pro_unlock`**(new_app.mjs 自动替换;历史例外:remcard 占用了裸 `pro_unlock`,两店保持不变)。Play 侧建商品时用与代码一致的 ID;设置页必须有「恢复购买」(restorePurchases)。**App 无需 INTERNET 权限**(结算经 Play Store 进程完成),零联网卖点保留;BILLING 权限由插件自动并入。抽成 15%(年 ≤$100 万 small business 档)。**✅ 2026-08-22:7 个在架 app(remcard/autosnore/echo-jot/orbit/daycount/fieldstamp/goldenscout)已全部接真内购,本地占位后门清零**(clean-alarm ⛔搁置未接)。**新 app 出厂即须接,不再留占位**——壳 `core/purchase.dart` 提供 `PurchaseService`(买/恢复/pending/错误降级)+ `PurchaseNotices`(把结果弹成 snackbar,不放就等于错误全部静默)+ `RestorePurchasesTile` + `ProPriceText`。**价格一律用 `ProPriceText`/`PurchaseService.price` 取商店下发的本地化价,禁止在 UI 里硬编码**(Play 按用户所在区计价,写死「¥18」给一个实际被扣 €4.99 的人看 = 客诉)。仍须经 Play Console 内部测试轨 + license tester 真机走通「购买→解锁→卸载重装→恢复购买」才准上生产轨。
- **大陆安卓商店**(华为/小米/OPPO/vivo):各家自有结算 SDK+软著+备案,是独立后续项目,**首发只做 Google Play**(海外+中文区用户靠 zh 本地化覆盖)。
- **iOS**:同 `in_app_purchase` 走 StoreKit,Apple 小企业档 15%;iOS 工程未配置,归三期。

## 上架自动化路线(三期,未做)

1. **一次性人工前置**:release keystore 生成→base64 进 GitHub Secrets(workflow 已支持自动切真签名);每个 app 首次在 Play Console 人工建应用+数据安全表单+内容分级(Google 政策要求,无法绕);Play Developer API 开 service account,JSON 进 Secrets。
2. **CI 自动上传**:build-app.yml 加 `publish` 可选 job——fastlane supply(或 gradle-play-publisher)把 AAB+双语商店文案(`store/listing.md` 转 `fastlane/metadata/android/{en-US,zh-CN}/` 结构)推 **internal 测试轨**;**晋级 production 保留人工点击**(最后闸门)。
3. **App Store**:macos runner + fastlane deliver + App Store Connect API key;需 Apple 开发者账号($99/年)+ iOS 工程补配;排在 Play 通道跑顺之后。
4. 节奏纪律不变:每周 1-2 个。

## 本机工具链(D:\dev)

| 组件 | 位置 | 备注 |
|---|---|---|
| Flutter stable | `D:\dev\flutter` | `D:\dev\flutter\bin` 需在 PATH |
| JDK 17 (Temurin) | `D:\dev\jdk17` | JAVA_HOME 指向此 |
| Android SDK | `D:\dev\android-sdk` | ANDROID_HOME;cmdline-tools/platform-tools/build-tools |
| Gradle 缓存 | `D:\dev\gradle-cache` | GRADLE_USER_HOME(C盘只剩6GB,必须重定向) |
| Pub 缓存 | `D:\dev\pub-cache` | PUB_CACHE |

以上环境变量已写入机器级(Machine scope),新开终端即生效。

## 壳工程(shell/)

`D:\toolapp\shell` 是模板 Flutter 工程,固化:

- **工具模块契约** `lib/tool/tool_module.dart`:每个 app 实现 `ToolModule`(name/icon/homeWidget/settingsItems)。壳的 main.dart 只认这个接口。
- **通用件** `lib/core/`:主题(Material 3,种子色可配)、设置页(评分引导/隐私政策/关于/语言)、本地存储封装(shared_preferences)、多语言脚手架(zh/en/ja)。
- **零网络权限**:AndroidManifest 默认不声明 INTERNET —— 无服务端工具的隐私卖点,如某 app 确需网络再单独加。
- **品牌占位**:app 名/applicationId/图标/主色 全部集中在 `branding.dart` + android 配置,由 new_app 脚本一次替换。

## 生成一个新 app 的步骤

1. **选题**:从 reports/ 选一条候选,确定 app 英文名(kebab-case)和 applicationId(`com.<你的域>.<name>`)。
2. **克隆壳**:`node scripts/new_app.mjs <name> <applicationId> "<显示名>"` → 产出 `apps/<name>/`(复制 shell、改包名/显示名/目录)。
3. **写芯**:AI 在 `apps/<name>/lib/tool/` 下实现工具逻辑(遵守 ToolModule 契约,纯本地)。
4. **品牌**:生成图标(1024px 主图标 → `dart run flutter_launcher_icons`)、主题色、商店文案(标题30字/简述80字/长描述4000字,中英双语)存 `apps/<name>/store/`。
5. **验收(本地)**:`flutter analyze` 零 error → `flutter test`。**⚠️ 本机(8GB RAM,多会话共存)出不了 release 包**——Gradle JVM 已连崩 4 次(系统提交内存耗尽,压到 Xmx1024m+SerialGC 仍崩),**出包一律走 CI**。
   - **⚠️ analyze+test 过 ≠ 装机能用**(2026-07-24 教训:5 个 app 审计出 3 个真机 bug、1 个核心功能不成立)。写码前必须过两道**纸面评审**:① **招牌功能架构评审**——凡涉及「可靠性」的核心机制(闹钟必须准时响=setAlarmClock/前台服务而非通知调度、小组件必须自刷新=provider 端实时算而非 Flutter 端烤死数值、相机必须能 resume),先确认所选方案在 Doze/国产 ROM/生命周期下真的成立再动手;② **运行时权限流程评审**——每个用到的危险权限(通知/相机/定位)要有显式请求+被拒时的可见反馈+去系统设置的出口,禁止静默失败。完成后**必须请独立审计 agent 通读代码**按「真机会不会坏」出报告,修完才算过。
6. **出包(CI)**:`gh workflow run build-app.yml -R noobclaw/laura --ref main -f app=apps/<name>`(先 push!CI 从 main 拉代码)→ `gh run watch` → APK/AAB 在 run 的 artifacts(`<slug>-apk`/`<slug>-aab`)。壳验证过:shell 5m49s 出包成功。仓库是 public,Actions 免费。
   - **机器验收关卡(smoke-test job,2026-07-24 加)**:出包后 CI 自动起 Android 34 模拟器,装 APK → 启动 → 30s 后进程必须还活着 → logcat 无 FATAL EXCEPTION → 截屏传 artifact(`<slug>-smoke`)。**smoke 挂 = 本轮不算完成**,修到绿为止;绿了也只证明「能装能启动」,传感器/闹钟/小组件等仍需真机。**用语纪律:过了 smoke 只能标「待真机验收」,真机核心功能验过才准写「待上架」。**
   - **⚠️ 插件多的 app 要调大 Gradle 内存**:壳默认 `android/gradle.properties` 是为 8GB 本机压小的(Xmx1024m / MaxMetaspaceSize=384m),CI 上跑轻量 app 够用,但**装了多个原生插件(相机/定位/PDF/图像等)的 app,R8 阶段会 `OutOfMemoryError: Metaspace` 挂掉**。CI 跑在 16GB runner 上,给该 app 的 `android/gradle.properties` 提到 `Xmx4096m / MaxMetaspaceSize=1024m` 即可(见 apps/fieldstamp)。母版不动,只改该 app 自己的。
7. **签名**:当前 CI 出的是 debug 签名(能装能测)。上 Play 前要配 release keystore:keystore 存 GitHub Secrets(base64)+workflow 里解码写 `key.properties`,**别把 keystore 提交进这个 public 仓库**。signing 步骤已做容错:secret 缺失**或非法 base64** 时自动回退 debug 签名,不再中断整个 build(2026-07-15 修:曾因 `ANDROID_KEYSTORE_BASE64` 非法 base64 令 `bash -e` 直接失败)。

## 三期(未做):上架

- Google Play:fastlane supply 或 Play Console API 上传 AAB + 商店素材;新 app 首次上架需人工在 Console 建应用+过数据安全表单。
- App Store:需 macOS 构建(GitHub Actions macos runner,须用户授权),fastlane deliver。
- 节奏:每周 1-2 个,勿触发商店反垃圾(Apple 4.3 / Google 重复内容)。
