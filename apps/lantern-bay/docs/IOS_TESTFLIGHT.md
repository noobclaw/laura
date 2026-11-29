# iOS 测试包交付

2026-11-29。引擎固定 Godot 4.4.1，复用本仓库 Apple 密钥，独立于 Flutter / Unity 流程。

- 工作流：`.github/workflows/lantern-bay-ios.yml`，手动 `mode=build`。
- Bundle ID：`com.laura.lanternbay`（遵循 Claude QA 中的项目命名）；版本 0.4.2，build 为该工作流递增 run_number。
- iOS 14+，arm64，iPhone / iPad 竖屏；使用最新 runner Xcode / iOS SDK。
- 官方 Godot 编辑器与模板 SHA512 固定校验；资源导出排除文档、QA 与工具。
- Apple 密钥只从 GitHub Secrets 注入 runner，任务后删除；不进入产物或 Git。
- 先执行规则、教学、成长和 Claude 存档回归；签名 IPA 另行留档并核验包名、版本、游戏包、隐私清单和 SHA256。
- 上传必须先找到这个 bundle 的 ASC 记录；分发仅限这个应用的内部测试组。未填写 group_id 时只选择该应用唯一的内部组，绝不借用其他 App 的组。
- 依次确认：构建成功、IPA 留档、Apple 上传、处理 VALID、关联测试组并回读。前一步不能冒充后一步。

## 已确认的前置缺口

2026-11-29 配置检查 run 46243805115：签名 API 可用，账号有其他应用和 Internal 组，但没有灯湾 App 记录。Apple 官方 Apps API 不支持新建 App；需在已登录的 App Store Connect 网站建立记录（iOS，名称 Lantern Bay，bundle 如上，SKU `lantern-bay-ios`）。Bundle 可由 Xcode 自动签名注册。需为灯湾建立自己的 Internal 组并加入现有测试人员。

本轮浏览器控制工具连续超时，尚不能代操作网站；构建和留档继续执行。没有应用记录时上传步骤明确报错，IPA 保留，不报告已经发给测试组。

## Claude 验收反馈

已合入 `claude/lantern-bay-qa@e29dda3`，包括 fd69736 的存档、字段清洗、撤销历史、语言排序、重试取消、后台保存等修复；本机七组 628 项通过（之后的 iOS 适配须重新验证）。额外补充 iOS 安全区和 AF-12 后台音乐暂停、前台按开关恢复。

`qa/QA-REPORT.md`、`ART-FIX-20261129-1.md` 原文保留。其他 AF 项目、D-01 难度调整、D-02 后续章节成长、真机触控/性能/音频、母语审校仍未完成。这是内部测试包，不是通过上架验收的商业成品。真实内购仍未接。

AF-06 中“先问是否喜欢，再只让喜欢者评分”不能直接照搬；后续系统评分必须保持中立，不按满意度筛选用户。

## 权威来源（2026-11-29 核对）

- https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_ios.html
- https://github.com/godotengine/godot/blob/4.4.1-stable/platform/ios/export/export_plugin.cpp
- https://developer.apple.com/documentation/appstoreconnectapi/apps
- https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/
- https://developer.apple.com/documentation/appstoreconnectapi/post-v1-betagroups-_id_-relationships-builds
