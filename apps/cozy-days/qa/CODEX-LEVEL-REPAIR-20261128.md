# 关卡可解性本地修复与二次核查

日期：2026-11-28。来源：Claude bab8f5a 的CR-01范围；实施：Codex，独立本地修改，未提交/推送。

## 范围与证据层级

Claude报告96关可解、25关无解、39关未定。本次不把模拟搜索结果当成无解数学证明，重点核验可解见证。

1. 原有96关的解序列逐个用真实SortingSession重放成功，保持其布局不动。
2. 25个Claude报告无解关卡，保留全部物品的属性/位置/类别/数量、全部需求与顺序及评分，仅调整叠放顺序。
3. 39关先在旧版布局上追加beam搜索（每关约1.5秒，3000宽、3次随机模拟核对），再用完全调用真实内核、不作强制收集剪枝的限时DFS（每关约1.5秒）找解。均未找到，因此按CR-01的备用范围重排。限时未找到仍记unknown，绝不改成无解证明。日志在repair-search和kernel-search。

## 实现与兼容

- 新内容版本neighborhood-4，原neighborhood-3仍走原归类和布局；旧关卡进行中存档继续按其roundEdition读取，重开才切到新版。
- 64关按需求顺序安排叠放：当前需求物品在后续需求物品上方；富余干扰物保持在下层。坐标不变，渲染和点击共享同一份新顺序与姿态。
- repair-stages.json是精确64关清单，其余96关stage深比较不变。没有修改原始stage-NNN.json。
- 160份最终序列由真实内核执行collect至done，0道具、默认2个需求箱与5格暂存；记录最终stage/forms SHA256和内容版本。

## 验证结果

- qa/tools/verify-repaired-stages.mjs：160/160 replayed，64 changed，0 unknown；同时比较96关不变、64关全物品多重集/需求/评分不变。
- node --test test/*.test.js：88 passed / 0 failed，日志verification/repair-tests-20261128.txt。
- 新增存档兼容测试：旧neighborhood-3第21关中途存档在新版继续一致，不重复扣体力；重开使用新版。
- 真实浏览器390×844：第21关开局、末步收集、胜利/返还体力/后续按钮可见。截图qa/evidence/repair-ui/stage21-start.jpg与stage21-win.jpg。末步检查点由真实引擎预执行，不是全181次人工点击录屏。
- 只使用18773隔离QA存档；玩家18767进度未注入/重置。实际运行构建game-DHR7SBB5.js。

## 尚未等同完成的部分

64关采用保守的可解性修复，可通过优先点击当前需求而无需暂存。这不是最终难度曲线，可能过于容易；尚无真人完成率、留存或内购转化证据。96个原有可解复杂关卡未被一起简化。未宣称160关真人通玩、所有分支可赢或整款达到上架标准。AF剩余美术、平台/支付/全部语言仍按原待办。

## 复现

在apps/cozy-days执行node qa/tools/verify-repaired-stages.mjs。最终逐关见qa/evidence/repair-verification/stage-NNN.json，summary.json为汇总。旧搜索证据与新回放证据分目录，不能把旧版搜索结论覆盖成新版结论。
