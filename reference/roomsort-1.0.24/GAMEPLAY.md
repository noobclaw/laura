# 玩法与数值阅读说明（Codex摘要）

这份摘要不是原作者文档。依据readable/core/game.js、rules.js、meta.js和apk-web中的调用链，原发布代码为最终核对依据。

- 盘面物品以实例uid、款式id、分类sortType/type、位置/缩放/角度和轮廓表示。候选物品先检查遮挡；接触/遮挡比例与精确遮挡数阈值在rules.js，形状算法在geometry.js。
- 可收集的物品按分类送进当前订单；当前没有需求的物品进入暂存。新订单装载时处理可匹配的暂存物品；订单进度、暂存状态和胜败判断应连同事件输出核对，不是简单三消。
- 默认3个订单位、先开放2个；默认7个暂存位、先开放5个。额外槽位、满栏失败变体、合并收取和分类匹配参数可能由调用方覆盖。不要只看常量就推定全部玩家行为。
- 提示、撤销、移出暂存/清栏、额外订单/槽位、鹰眼等行为在game.js，数量上限见default-values.json；解锁/礼包/每日/成就/相册/活动参数在apk-web/game/src/services及原包JSON中。
- 默认体力上限5、入场参数1、每1800秒恢复1、广告参数奖励1、默认胜利奖励0；meta还实现失败扣体力变体、奖励策略、存档和迁移。是否入场扣或失败扣，要结合lifeRule和配置路径确认。
- 默认星级系数star3PerItem=3、star2PerItem=5；具体阈值/覆盖规则请看Meta.starsFor及传入starRule，不能忽略关卡或实验规则。
- 包内有Firebase客户端调用配置，但本包排除net模块，且不存在由此可恢复的完整服务器实现。只做离线研究，不对原服务发请求。

默认参数清单见default-values.json。原内容的catalog、level-sequence、bundled-level-delivery、level-content、outline-geometry和随机布局相关模块均在apk-web中，可追踪真实内容合成而非只读一个历史level-N.json。
