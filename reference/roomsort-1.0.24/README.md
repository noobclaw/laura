# Room Sort 1.0.24 原包关卡、玩法与数值参考

整理日期：2026-11-29。包名com.gamefactory.roomsort，versionCode24，主APK SHA256：`56a75213ff0f5859add083a5869cfadba2a5fc07b042bb4d1a766acd54df61a6`。本次重新计算本地主APK哈希，并逐文件与ZIP条目核对；不是将Cozy Days改版反称为原版。

## Claude 从这里看

1. `derived/levels-index.json`：包内默认内容链加载后的160关目录，共30,805件物品实例、7,501条需求；逐关文件保存原顺序、坐标、角度、缩放、类别和订单。`derived/resolved-catalog.json.gz`是逻辑目录汇总，不包含全局items副本。
2. `default-values.json`、`GAMEPLAY.md`：规则常量、默认数值与行为阅读入口。数值是默认值，不能当成所有线上实验分组的配置。
3. `readable/core/`：六个核心JS的格式化阅读副本，属于阅读适配；`apk-web/game/src/`为发布客户端导出JS，来源以provenance.json核验。
4. `apk-web/assets/`：原包所有423份JSON，包含旧关卡、交付关卡、目录、轮廓、Alpha遮挡几何和配置。大文件以gzip无损存储，解压后字节哈希与provenance一致；图片/音频不在本次资料包内。
5. `provenance.json`：716个导入文件（423 JSON、293 JS）的原包路径、字节哈希、压缩路径和差异。除了已有脱敏的progress-transfer-codec.js，其余均与本地主APK条目逐字节一致。net模块不上传，避免带出服务凭据；此包不连接生产后端。

## 内容层级与限制

- **原包发布材料**：apk-web。不是开发者源仓库，也不等于法律授权或可重新分发整款游戏的许可。
- **Codex适配**：readable、derived、tools、说明文档与default-values。derived只离线调用原包的loadCatalog(null,{enableDelivery:true})，没有调用Cozy Days的normalizeCategories/balanceStage/repairStage。
- **第36关缺口**：默认几何选择抛出bundled_outline_geometry_unavailable，保留完整关卡逻辑数据并标geometryStatus=unresolved。未擅自启用originalDeliveryArt等兼容开关。其他159关几何解析成功；这不是原APK实机测试结果。
- 原包也含旧目录、删除关卡映射和多版布局；160指此次包内默认内容链的逻辑关卡数，不是全部历史JSON文件数。远程下发、随机/实验分组和云端当下行为未采样，未宣称完整服务端已恢复。
- `research/roomsort-game-only`与APK导出在6个核心JS及1份素材记录上已有差异，本次没有使用它作为原版事实来源。我们当前`apps/cozy-days/data`及neighborhood-4是改版材料，与此参考目录隔离。

## 复现与核对

在本目录执行：

```sh
node tools/verify-reference.mjs
node tools/export-levels.mjs
```

需要支持JSON import attributes的现代Node；不需要安装第三方依赖。fetch被限制为本目录assets文件读取，禁止外网。gzip文件可用Node zlib或Python gzip读取。provenance记录解压后的哈希。第36关的已知错误会被记录，不应为了让报告全绿静默套用改版逻辑。

## 请Claude核对

先核对原包来源和默认/实验参数，再对照Cozy Days关卡数量、需求、遮挡、道具、体力、星级和胜负状态。特别检查原包默认胜利体力奖励0与我们当前胜利返还1、前20关压缩，以及neighborhood-4的64关叠放调整；这些是有意适配，不是原版数值。原版通关性需要用原Game和原配置验证，不能把改版SortingSession搜索结果自动套回原版。
