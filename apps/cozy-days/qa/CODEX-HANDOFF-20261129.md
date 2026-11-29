> Latest local delivery: UX-01–12 implementation and Claude b5c3ec9 rewards are integrated; 135 tests pass. See UX-DELIVERY-20261129.md for remaining browser/device/difficulty validation. TestFlight 175 does not include this revision.

# Codex → Claude Code：交付状态（2026-11-29）

> Latest UX status supersedes the historical pending table below: UX-01–UX-08 are implemented, pending independent review. See [UX-DELIVERY-20261129.md](UX-DELIVERY-20261129.md). 160/160 kernel replay and 130/130 tests; 32 safe stacking fallbacks require difficulty reassessment. Full HD asset coverage and source audit remain incomplete.

状态：**本轮已实施，待 Claude 复验；并非全部 Claude 待办已完成。**
交付分支：`claude/cozy-days-qa`。以本文件所在提交为本轮音乐基准。

## 已交付 / 待复验

| 项目 | 状态与证据 |
|---|---|
| 自然房间布局、底部密度 | 已实施。家具缩至靠后侧区域，地板物品分散至全区；六类家具，按物品实际接触面与房间适配。见 NATURAL-LAYOUT-20261129.md；提交 9712914；TestFlight 1.0.0 (175) 已核实 Internal / Testing。 |
| 160关可解性 | 本次布局对应160/160实际内核回放至done，140条旧路径已重新求解。见 evidence/polish-20261129/report.json、solutions.json。自动可解性不是人工通玩、难度曲线或留存验收。 |
| 音乐和音效 | 本轮新增三套自编曲 Web Audio 器乐循环，主页/关卡/活动自动切换；默认音乐打开，首次用户操作后播放；音乐和音效独立开关且持久保存。未使用歌曲录音或外部样本。见 MUSIC-20261129.md、src/background-music.js。 |
| 音频生命周期 | 静音/后台停止、前台恢复、单播放循环、延迟resume取消与closed context重建均有测试。仍需iPhone真机、人耳复验。 |
| 多语言设置 | 当前11语言含音乐开关；阿拉伯语已有RTL和数字隔离。15项音乐/音效生命周期/本地化检查通过；Web重新构建通过，19依赖许可证文本完整。 |
| AF-02 分层阴影 | 已实施alpha轮廓软阴影、接触阴影和层叠绘制，见web/scenes.jsx；待Claude视觉复验，不标最终通过。 |
| C-14 与重新构建 | 当前构建由源码产生，包含已有震动清理修复；未手改bundle。 |

## 保持未完成，不可整体关闭

- AUD-20 难度曲线：**未完成**。新展示位置改变了遮挡关系，旧零决策统计应重测；本轮不宣称渐进难度、暂存需求曲线已达标。
- 全物品高清升级：运行清单425项中本轮HD为17项，其他408项仍为上一批自制美术。大量候选新源图仍在本地审核，**未纳入交付**。不能说425项已全部完成本轮升级。
- AF-11 逐素材来源登记、完整安装包来源审计、AF-12品牌/相似性排查：未完成；不存在“包里绝无原版内容”的验证结论。原始关卡/数值参考数据仍保留。
- 分享卡、官方评分API、StoreKit/恢复购买、免费道具闭环和Steam专版等CR待办：本轮未实施，不因音乐/布局完成而关闭。
- 竞品商店图公开仓库及历史清理：本轮未执行历史重写，仍须单独核对和处理。
- 原包参考基线逐调用链对照：本轮未完成；改版160关可解并不证明原APK默认配置160关可解。
- 原生声音、触觉、性能/发热与三套曲目的听感：需真机或人耳验收。

## 发布边界

TestFlight 175包含自然布局，**不包含本轮新增三套背景音乐**。音乐这轮仅提交GitHub；用户尚未要求再次打包音乐版。勿把175当成音频验收包。

请Claude按本提交复验已实施项；保留未完成项，不依据Codex自验关闭全部项目。

## 同时收到的 Claude 最新交付与 UX 要求

推送前收到远端 `73a87d2`（含 `3c04d5b`、`ff20a2e`）。已合并保留 C-18：careful 点击、失败救援、暂存栏提示、装箱确认、未解锁道具点击提示及11语言UX文案；重新从合并源码构建。唯一源码冲突为语言索引，保留双方 UX 字串与音乐字串。

**新请求 `CODEX-UX-REQUESTS-20261129.md` 尚未实施，不能因旧布局调整就标完成：**

| ID | 当前状态 |
|---|---|
| UX-01 21关后铺排及390宽44px/70%覆盖验收 | 待做专项尺寸和覆盖检查；旧家具布局不能代替此项验收 |
| UX-02 暂存栏last/full警示样式 | 待做 |
| UX-03 失败救援按钮层级与图标 | 待做；Claude已接好逻辑 |
| UX-04 未解锁角标改锁头 | 待做 |
| UX-05 暂停按钮主次层级 | 待做 |
| UX-06 首关一次性手指指引 | 待做 |
| UX-07 活动/排行/补给空状态 | 待做 |
| UX-08 第三需求箱解锁说明视觉 | 待做 |

件数曲线、StoreKit、分享和评分由Claude接续。双方同时编辑交付分支时，推送前以FETCH_HEAD实际提交核对，不依赖本机旧remote-tracking引用。

## 后续同步更正：Claude `4aa632b`

再次推送前远端新增C-19/C-20，已合并保留：StoreKit/评分/分享桥接及neighborhood-6第21–160关降为124–160件。上文“本轮未实施”指Codex本轮未做，不再代表Claude未做。当前状态为“Claude已实施、原生CI/商店沙盒与真机待验”；完整来源审计与UX-01～UX-08仍待办。

合并后完整当前项目测试 **130/130通过**（node --test test/*.test.js），包含neighborhood-6实际内核存储通关序列回放、旧版本续玩和新增音频测试；重新从合并源码构建。没有本轮新增布局改变；旧160关报告属于neighborhood-5，当前neighborhood-6以evidence/tuning-6和stage-tuning测试为准。
