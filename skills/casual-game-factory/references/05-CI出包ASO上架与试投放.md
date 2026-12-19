# 05 · CI 出包、ASO、程序化素材自检、上架与试投放（G8–G9）

---

## 一、CI 出包与六步交付纪律

1. **100% GitHub Actions CI 构建**：严禁在本地电脑拼环境打包交付。
2. **版本号单调递增防传错包**：每次重建必须更新 `versionName / versionCode / buildNumber`，产包带版本号，严禁覆盖同名文件（静默覆盖易导致上传旧包）。
3. **交付状态严格分六步汇报**：
   `① 本地提交 → ② 推送远端核对 SHA → ③ CI 构建全绿 → ④ 上传目标后台 → ⑤ 平台处理完毕（确认无 ITMS-90683 等失败） → ⑥ 加入测试组可安装`  
   **未确认到第 6 步，严禁告知用户「已可更新测试」。**

---

## 二、多平台出包适配与防坑清单

### 2.1 App Store（iOS）
- Bundle ID 统一 `com.laura.<game>`，内购前缀对齐（如 `com.laura.<game>.remove_ads`）；仅发 iPhone 竖屏（`TARGETED_DEVICE_FAMILY=1`），除非 `PLAN.md` 写了 iPad 专版；
- **iOS WKWebView 防白屏硬红线（曾踩过 PegBurst 实机白屏坑，永久一票否决）**：
  1. **凡走本地回环 `http://127.0.0.1:<port>/` 的 `WKWebView` 壳，`Info.plist` 必须显式写入 `NSAppTransportSecurity -> NSAllowsLocalNetworking = true`**（否则 iOS 实机 ATS 静默拦截 `-1022` 直接白屏），且打包校验脚本 `ios_testflight.py verify` 必须硬断言该键为 `True`；
  2. 本地服务器路径防穿越校验必须同时对 `root` 与 `file` 双方调用 `.standardizedFileURL`（防 iOS 真机 `/private/var` 与 `/var` 前缀不一致 404），完整支持 `html/js/css/txt/json/png/svg` MIME；若走 `file://` 加载则严禁使用 `<script type="module">` 或 `fetch()` 相对路径；
  3. `WKWebView` 必须关闭默认白底（`isOpaque = false` + 设置游戏主题底色 + `.ignoresSafeArea()`）、实现 `didFailProvisionalNavigation`/`didFail` 重试与 JS `ready` 握手超时兜底；
  4. **CI 真机级 iOS 模拟器启动验图硬关卡（未过严禁传 TestFlight）**：GitHub Actions `macos-latest` 流水线在上传 TestFlight 之前，必须编译 `iphonesimulator` 产物、用 `xcrun simctl` 启动一台真实 iPhone 模拟器安装并运行 App、等待渲染后截屏 `sim-launch.png`，用脚本程序化断言**非白屏 / 非纯色**（近白像素 `< 80%`、画面 RGB 标准差 `> 18`、独立色数 `> 64`）并上传 `sim-launch.png` 供审图；**仅跑桌面 Chrome Playwright 不算 iOS 真机可运行验收！**
- **TestFlight 自动分发组幂等性**：`Internal` 组开启自动分发（`hasAccessToAllBuilds=true`）时，调用 `POST /v1/builds/{id}/relationships/betaGroups` 可能返回 HTTP 422；分发脚本必须先查 `GET /v1/betaGroups/{gid}/builds` 成员关系，已挂接或 409/422 后核实已挂接即视为成功；
- StoreKit 2 真实商品校验：商品拉不到显「连不到 App Store，点击重试」并在打开商店时重拉，严禁整块隐藏商店；设置页展示拉取到的商品数（如 `Store: 6`）便于真机排障；
- 核查 `PrivacyInfo.xcprivacy` 与全部权限 10 语说明（防 `ITMS-90683`）；代码修改道具包内容时，同步更新 ASC 商品描述；
- 上架前必须真机跑通真实内购「购买 → 卸载重装 → 恢复购买」。

### 2.2 Google Play（Android）
- 沿用仓库唯一 `ANDROID_KEYSTORE_*` 签名密钥（永不换钥，换钥 = 老玩家无法覆盖升级）；输出 ARM64 AAB，接入 Play Billing；
- 个人账号封闭测试需 **12 名测试员连续 14 天**，以控制台仪表盘「目前已有 N 名测试人员选择参与」为准；
- 评分引导严禁前置满意度筛选弹窗，仅直调 Play In-App Review API。

### 2.3 国内 H5 小游戏（TapTap / 微信 / 抖音）
- **TapTap CN 运行形式与打压缩包红线（实测 `developer.taptap.cn` v3）**：
  - 纯 HTML/JS 作品在后台「所需资质 → 运行形式」**必须选 `网页游戏`**（而非 `TapTap 小游戏`——后者专指 `game.json + main.js` 微信/Unity 小游戏包并会强弹小游戏开发者协议与前置 ICP 备案）；`移动端` 开、`Android/iOS` 保持 `敬请期待`、`有应用内付费` 不勾选（纯 IAA 广告变现）；
  - **H5 包目录结构铁律**：按 TapTap 打包规范，上传至 `/store/packages/h5` 的 `.zip` **解压后必须只有一个顶层文件夹，且该文件夹下包含 `index.html`**（即打包 `dist/taptap_cn/pkg/` 父目录使 zip 内为 `<game>/index.html`，绝不可把 `index.html` 直接散放于 zip 根层，也严禁 zip 套 zip）。
- **包体压缩**：图片转有损 WebP（`quality=82, alpha_quality=90`）、关卡/遮罩数据按内容哈希去重（CI 逐关校验还原后 100% 一致）、禁用未裁剪重引擎、商店素材加 `.gdignore` 防打进包、字体按需裁子集且 CI 检查零缺字；
- **胶囊避让**：读 `getMenuButtonBoundingClientRect()` 动态留白（拿不到固定留 100px），冒烟测试注入假胶囊断言零按钮重叠；
- **存档与激励广告**：引擎存盘同步镜像至平台存储防 WebView 清缓存；**激励视频奖励设计绝不能破坏存档合法性校验**（领奖后清理冲突撤销历史）；CI 产包上传父目录防「zip 套 zip」；个人无版号走 H5 小游戏 + 备案。

### 2.4 TapTap 国际版（taptap.io）
- 出 APK 接 TapTap Payments SDK（CI 先用 `javap` 印出 SDK 真实 API 签名防盲猜）；
- 发货后必调 `finishPurchaseAsync`（否则 3 天自动退款），`onResume` 查未完成订单补发；
- 从 Manifest 移除 `com.android.vending.BILLING`；出包脚本逐语种替换 `App Store` 为 `TapTap` 并断言零残留；
- `app_name` 必须与后台英文游戏名逐字一致；Python 解析 APK Sig Block v2 校验签名 MD5；后台商品审过后再执行「批量上架」。

### 2.5 Steam（桌面端）
- Godot 4.x CI 无头导出 Windows / macOS / Linux，验键鼠 + 手柄双操作与窗口缩放，关闭移动端广告/分享桥。

---

## 三、名字查重、ASO 与程序化素材自检

### 3.1 先查重、再出图、三表语言一致
1. **名字查重**：中文名查 TapTap 搜索 + App Store 中国区，英文名查 App Store 美区 + Google Play，截图存 `qa/evidence/name-check-<日期>.png`；同名、近名、站内热梗一律换名。
2. **三表语言数相等**：送审前脚本强制核对 **`商店语言数 == 游戏内语言数 == 每个内购商品语言数`**。

### 3.2 ASO 三层（`store/aso.md`）
- **能搜到**：实测目标区 10–15 个玩家真实搜索词，主攻头部评价 <5,000 的蓝海/高缺口词；标题（≤30）= 主词 + 品牌；副标题（≤30）= 第二主词 + 差评反杀楔子；关键词（≤100，逗号无空格）= 长尾词，不重复标题词、不放竞品商标。
- **搜到后被点**：描述首句就是差评反杀核心卖点（不写「欢迎使用」）；商店内购名称必须与游戏内该语种字串完全一致；首张截图 = 满屏高质感实机画面 + 大字标题卖点。
- **装后拉新**：合规成就时刻好评引导 + 1080×1350 分享图带品牌标识。

### 3.3 素材分工与程序化自检（严禁只靠肉眼看）
- **分工**：Gemini 写 `qa/STORE-BRIEF-<日期>.md`（尺寸、4:3 安全区、头部参考、禁用元素、每图用途）并录原始素材；**Codex 制作图标、宣传图、截屏与宣传片**；Gemini 用脚本逐件自检通过后再上传。
- **程序化硬检测项（任一不通过直接打回重做）**：
  1. **黑白边 = 0**：脚本逐行算上下左右像素标准差，连续 <2 即有边条；只裁边条保原宽，**严禁插值放大模糊**。
  2. **大面积纯色块 < 40%**：切 16×16 网格算标准差 <3 的小块比例，>40% 直接淘汰（不送深色面板/背包/英雄列表当主截图，全用满屏实机游玩画面）。
  3. **图标满版方图**：≥512/1024 直角方图，不用纯白/纯黑/透明底，缩到 60px 一眼可辨。
  4. **顶图与推广图分两张**：16:9 原生渲染（≥1920×1080），画面仅放游戏名/Logo（放 4:3 安全区），禁止标语、假按钮、手机壳、UI 杂字。
  5. **宣传视频零黑帧**：原生 1920×1080（10–12 Mbps），前 3–5 秒直入核心实机玩法，`ffmpeg -vf blackdetect=d=0.03:pix_th=0.10` 必须为 **0**（片头片尾硬切不用淡入淡出）。
  6. **质感并排**：宣传图与视频同本品类商店首页头部并排对比存 `qa/evidence/`，明显差一截绝不上传。

---

## 四、首次提审清单（App Store 基准，其他平台同口径对齐）

1. **256btc 隐私页自动部署实测 200**：将 `privacy/<game>/index.html` 部署至 `https://256btc.com/privacy/<game>/`（可通过本机持久化 Chrome CDP 自动化上传宝塔），实测带/不带斜线均返回 HTTP 200 且 10 语菜单切换正常，内容与 App Privacy 声明逐条一致。
2. **后台全量填满**：App 信息（副标题/分类/内容权利）→ 年龄分级 → App 隐私（发布）→ 定价与地区 → 版本页（描述/关键词/支持网址 `https://256btc.com/support/`/版权/审核联系人、**取消勾选「需要登录」**、选 build、多语截屏）→ 关联全部内购商品及审核截图。
3. **满配 6 项英文 App Review Notes（防 2.1 退回铁律）**：
   1. `Purpose & Target Audience`（核心玩法与受众）；
   2. `Setup & Access`（写明 No login/account required + 首局游玩与进入各核心页面的具体步骤）；
   3. `External Services`（写明 100% offline 或精确列出已接入的官方支付/广告 SDK）；
   4. `Regional Differences`（写明全球功能一致 + 支持语言总数）；
   5. `Regulated Industry / Third-Party Material`（写明全原创/CC0/CC-BY 授权素材，无侵权 IP）；
   6. `In-App Purchase`（逐条列出 Product ID、价格、类型、触发入口与解锁关卡、Restore Purchases 验证路径）。
4. **首次送审必带 1–2 分钟完整操作录屏**：从主屏点图标启动 → 核心玩法玩一局（含高潮与结算）→ 打开签到/进度 → 用沙盒走完一次内购（拍到系统确认框与道具到账）→ 切换一次语言 → 展示分享与评分入口。
5. **上架节奏与用户确认红线**：同类小游戏上架节奏控制在 **每周 1–2 款**（防 4.3 垃圾审查）；涉及账号登录、实名收款、签署协议、隐私声明发布与最终「提交审核」按钮一律请用户本人确认执行。上架状态最终以 iTunes lookup / 商店实查为准。

---

## 五、试投放、留存止损与复盘（G9）

1. **先便宜区试水，再扩高 LTV 区**：先在低买量成本市场试投放 **14–40 天**，验证留存与付费转化后再放大美区、日区、沙特/阿联酋等高 LTV 地区。
2. **核心达标线（开工前写死在 `PLAN.md`）**：
   - **留存目标**：次日留存（D1）≥ 35%、7 日留存（D7）≥ 15%、30 日留存（D30）≥ 5%；
   - **回本目标**：单用户收入（LTV）≥ 买量成本（CPI）的 **1.5 倍**，才允许扩大投放预算。
3. **铁血止损与单款深耕**：
   - 到期未达止损线即果断停投、归档复盘，立即切往打分表下一个 P0 付费赛道；
   - 一旦达标，暂停开新坑，集中做内容更新、付费页/定价 A/B 测试与买量素材迭代，并把每轮新踩的坑同步回写至本 skill。
