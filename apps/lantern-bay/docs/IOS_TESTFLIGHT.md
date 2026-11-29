# iOS 测试包交付

## 当前交付：0.4.3（6）已分发

2026-11-29 21:06（北京时间），Apple 处理 VALID，已回读确认进入 **Lantern Bay Internal**。

- App ID：6840567995；Bundle ID：com.laura.lanternbay。
- 构建源码：c0bafcad0eb402b30b8c155323217ca572c0f084。
- [成功工作流](https://github.com/noobclaw/laura/actions/runs/46265113419)。
- 签名 IPA：58,239,389 bytes，SHA256 `031ce548600efcd0e05850619509eaf0a6bc90eb68299883fa83d080453d683b`。
- Apple build ID：c1978e18-8e4c-4253-a411-99aecce4493d。
- iOS 14+，iPhone/iPad。新版图标、签到、新音乐和三档打赏入口已从实际 IPA 内游戏包核对。
- 当前支付关闭，仅提供展示、购买请求和恢复购买接口；真实支付由 Claude 按 [接入说明](CLAUDE_IAP_HANDOFF.md) 完成。
- 实体设备试玩、付款沙盒尚未验证；未提交 App Store 公开上架。

机器可读回执见 `qa/IOS-DELIVERY-20261129-043.json`。以下为构建流程与历史记录，早期缺少 App 记录的问题已解决，无须重复创建。

## 构建流程

2026-11-29。引擎固定 Godot 4.4.1，复用本仓库 Apple 密钥，独立于 Flutter / Unity 流程。

- 工作流：`.github/workflows/lantern-bay-ios.yml`，手动 `mode=build`。
- Bundle ID：`com.laura.lanternbay`（遵循 Claude QA 中的项目命名）；当前版本 0.4.3，build 为该工作流递增 run_number。
- iOS 14+，arm64，iPhone / iPad 竖屏；使用最新 runner Xcode / iOS SDK。
- 官方 Godot 编辑器与模板 SHA512 固定校验；资源导出排除文档、QA 与工具。
- Apple 密钥只从 GitHub Secrets 注入 runner，任务后删除；不进入产物或 Git。
- 先执行规则、教学、成长和 Claude 存档回归；签名 IPA 另行留档并核验包名、版本、游戏包、隐私清单和 SHA256。
- 上传必须先找到这个 bundle 的 ASC 记录；分发仅限这个应用的内部测试组。未填写 group_id 时只选择该应用唯一的内部组，绝不借用其他 App 的组。
- 依次确认：构建成功、IPA 留档、Apple 上传、处理 VALID、关联测试组并回读。前一步不能冒充后一步。

## 早期前置缺口（已解决）

2026-11-29 配置检查 run 46243805115：签名 API 可用，账号有其他应用和 Internal 组，但没有灯湾 App 记录。Apple 官方 Apps API 不支持新建 App；需在已登录的 App Store Connect 网站建立记录（iOS，名称 Lantern Bay，bundle 如上，SKU `lantern-bay-ios`）。Bundle 可由 Xcode 自动签名注册。需为灯湾建立自己的 Internal 组并加入现有测试人员。

本轮浏览器控制工具连续超时，尚不能代操作网站；构建和留档继续执行。没有应用记录时上传步骤明确报错，IPA 保留，不报告已经发给测试组。

## 早期 Claude 验收反馈

已合入 `claude/lantern-bay-qa@e29dda3`，包括 fd69736 的存档、字段清洗、撤销历史、语言排序、重试取消、后台保存等修复；本机七组 628 项通过（之后的 iOS 适配须重新验证）。额外补充 iOS 安全区和 AF-12 后台音乐暂停、前台按开关恢复。

`qa/QA-REPORT.md`、`ART-FIX-20261129-1.md` 原文保留。其他 AF 项目、D-01 难度调整、D-02 后续章节成长、真机触控/性能/音频、母语审校仍未完成。这是内部测试包，不是通过上架验收的商业成品。真实内购仍未接。

AF-06 中“先问是否喜欢，再只让喜欢者评分”不能直接照搬；后续系统评分必须保持中立，不按满意度筛选用户。

## 权威来源（2026-11-29 核对）

- https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_ios.html
- https://github.com/godotengine/godot/blob/4.4.1-stable/platform/ios/export/export_plugin.cpp
- https://developer.apple.com/documentation/appstoreconnectapi/apps
- https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/
- https://developer.apple.com/documentation/appstoreconnectapi/post-v1-betagroups-_id_-relationships-builds

## 早期实际产物：0.4.2（3）

- 构建提交：`3a1bc6199d2c242c6e1acf3dd2228b2faf87c205`。
- 工作流：https://github.com/noobclaw/laura/actions/runs/46244940103
- IPA 制品：https://github.com/noobclaw/laura/actions/runs/46244940103/artifacts/15303697350
- 版本 0.4.2 / build 3，42,316,440 bytes，iOS 14+；Xcode 26.3 归档、App Store Connect 分发签名导出成功。
- SHA256：`5cb2e11f923275a342316f6fa106b8dedb75f729ff655ab26dc11f3693863260`。
- `ARCHIVE SUCCEEDED` / `EXPORT SUCCEEDED` / 制品上传成功。最终上传步骤以 `LANTERN_APP_RECORD_MISSING` 失败；没有上传 Apple、没有分发或发送测试邀请。
- 签名制品的保留时间至 2026-12-29；应在过期前完成分发。

应用记录和自己的 Internal 测试组建好后，可直接手动运行同一工作流：`mode=distribute`，`source_run_id=46244940103`，不必重新构建。会再次核验下载 IPA 的 bundle / SHA256，沿用其 build 3，只选择灯湾自己的组；必须处理为 VALID 并回读组中包含该 build 才报告分发完成。

本地新增 `qa/tests/validate_ios_lifecycle.gd`：5 项后台声音、保存、前台恢复及桌面安全区回退检查。它使用合成生命周期事件，未冒充手机硬件验证。对应当前 source 的完整八组检查结果见 `qa/results/summary.json`。
