# TapTap 小游戏版（H5）

同一份代码出两种包：原生 App（`apps/cozy-days-ios`，无广告）和 TapTap H5 小游戏（本文）。差别只在 `src/platform/`：

| 文件 | 用在哪 | 内容 |
|---|---|---|
| `src/platform/host.js` | Web 预览、iOS/Android 壳 | localStorage，无广告 |
| `src/platform/host-taptap.js` | 仅 TapTap 包 | `tap.setStorageSync` 存档（写后读回校验，同时写 localStorage）+ 激励视频 |
| `src/platform/taptap-config.js` | 仅 TapTap 包 | 激励位 ID（竖屏 / 横屏） |
| `src/ad-rewards.js` | 共用（纯规则） | 每种奖励的内容与每日上限 |

`web/build-taptap.mjs` 打包时把 `host.js` 换成 `host-taptap.js`；如果广告代码出现在原生用的 `build/` 里，构建直接失败。

## 变现：只有激励视频

个人开发者没有版号，不能内购，所以 TapTap 包里**隐藏补给站**，改为玩家自愿看视频领取：

| 场景 | 奖励 | 每日上限 |
|---|---|---|
| 体力不足（选关时） | +1 体力，然后直接进关 | 5 次 |
| 道具用完 / 输了要救场（移回、加格子） | 该道具 +1，然后直接使用 | 6 次（各道具合计） |

只有 `onClose` 回报 `isEnded: true` 才发奖；中途关闭、无广告、不在 TapTap 里都不发。没有插屏、没有横幅、不自动弹。发奖与上限检查在存档的同一次写入里完成（`PlayerJournal.grantAdReward`），连点两次不会超限；前一天的广告记录会在下一次领奖时清掉，存档不会越积越大。

## 上架步骤

1. 后台开通小游戏：基础信息 → 游戏平台 → 小游戏（先同意《TapTap 小游戏开发者协议》）。
2. 开通广告：商店 → 小游戏广告 → 申请开通（需财务主体与收款账户）。通过后把竖屏激励位 ID 填进 `src/platform/taptap-config.js`，或设成 GitHub 仓库变量 `TAPTAP_PORTRAIT_UNIT`（CI 打包时覆盖配置文件）。**ID 为空时游戏里不出现任何看视频按钮。**
3. 出包：GitHub Actions →「Build TapTap H5 (cozy-days)」→ 填版本号（V x.y.z）→ 下载产物 zip（下载下来的就是可直接上传的包：里面只有一个 cozy-days/ 文件夹，index.html 在它里面，这是 TapTap H5 包的要求）；或本地 `pnpm run build:taptap`（需先 `pnpm install`）。zip 里只有一个 `cozy-days/` 文件夹，`index.html` 在里面。
4. 上传：游戏包管理 → 小游戏管理 → 包体管理 → 上传包体，扫码自测。
5. 资质：小游戏管理 → 小游戏资质 → 小游戏前置备案（无内购不需要版号；约 20 个工作日，工信部短信 24 小时内必须认证）。
6. 资料页「游戏下载和获取 → H5小游戏」选中包体，提审。

## 待真机确认

- 包体约 46 MB（zip）。官方文档写整包不超过 60 MB；如果 H5 上传提示更低的上限，需要把 `data/` 和 `presentation/` 放到 CDN 远程加载。
- `tap` 存储和激励视频在 TapTap App 里的真实表现。目前用模拟的 `tap` 测过：单元测试 `test/taptap-minigame.test.js`，以及 CI 里用 Chrome 跑的 `qa/tools/taptap-smoke.mjs`（耗尽体力 → 看完视频 +1 体力进关 → 中途关闭不发奖 → 存档写进 tap 存储 → 补给站隐藏）。
- 没有接 TapTap 登录：游戏纯单机、不联网，存档只在本机。如果审核要求登录，再加。
