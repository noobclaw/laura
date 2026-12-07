# Rootpass 竞品拆解

> 2026-12-06 · 材料：美区商店描述（iTunes lookup 逐条读）、Pipe Trades Pro 最近 40 条 1–3★、Construction Master Pro 最近 40 条 1–3★、美区 8 个主词前 20。没有拿到任何竞品的安装包或源码 —— 本拆解只基于商店页与评价，「没写」不等于「没有」。

## 0. 材料清点
| 材料 | 有 | 备注 |
|---|---|---|
| 商店描述 | ✓ | Pipe Trades Pro、Pipe Calc Elite、Pipe Fitting、ISOFITTER、ASME Toolbox、Spoolset |
| 评价 | ✓ | Pipe Trades Pro 500 条中 1–3★ 40 条全读 |
| 安装包 / 源码 | ✕ | 未取得；不做反编译 |
| 实机试用 | ✕ | 待用户装机对比（订阅类需付费） |

## 1. 巨头快检
主词前 10 无 Apple/Google/Microsoft/Adobe；最大的是 Construction Master Pro 40,955（建筑通用，非管工专用）与 Pipe Trades Pro 4,469，均 <10 万。**通过。**

## 2. 功能盘点（T-区块-序号）
| 编号 | 功能 | Pipe Trades Pro | Pipe Calc Elite | Pipe Fitting | ISOFITTER | ASME Toolbox |
|---|---|---|---|---|---|---|
| T-CALC-01 | 英尺-英寸-分数计算（到 1/64，可混公制） | ✓ | ✓ | 1/16 | ✓ | — |
| T-CALC-02 | 三角/直角三角形求解 | ✓ | ✓ | ✓ | ✓ | — |
| T-CALC-03 | 单位换算、DMS、乘方开方、百分比、记忆键 | ✓ | ✓ | — | — | — |
| T-OFF-01 | 简单偏移（任意两项求其余，标准角+任意角） | ✓ | ✓ | ✓ | ✓ | — |
| T-OFF-02 | 滚动偏移（rise/roll → true offset → travel/setback） | ✓ | ✓ | ✓ | ✓ | — |
| T-OFF-03 | 平行管回切（等间距/不等间距） | ✓ | ✓ | ✓ | — | — |
| T-OFF-04 | 背靠背弯头（X°+Y°、90°+X°） | — | — | ✓ | — | — |
| T-OFF-05 | 焊缝间隙（welder's gap）计入切长 | — | ✓ | ✓ | — | — |
| T-FIT-01 | 弯头 take-out：对焊 LR/SR/3R、螺纹 150/300/3000/6000 | ✓ | ✓ | 对焊 | ✓ | 表 |
| T-FIT-02 | 任意角弯头切割（cut-back、arc 长度） | ✓ | ✓ | ✓ | ✓ | — |
| T-FIT-03 | 螺纹旋合量（thread make-up） | — | ✓ | — | ✓ | — |
| T-FIT-04 | 自定义 take-out | — | ✓ | — | — | — |
| T-FIT-05 | 法兰 take-out / 尺寸（B16.5、B16.47） | — | — | — | ✓ | ✓ |
| T-FIT-06 | 三通、异径、管帽、olet 尺寸 | — | — | — | 部分 | ✓ |
| T-DATA-01 | 管材数据：材质×尺寸×壁厚号 → OD/ID/壁厚/面积/重量 | ✓ 到 42" | ✓ 7 材质到 42" | — | ✓ | ✓ |
| T-DATA-02 | 充水重量（水或自定密度） | ✓ | ✓ | — | — | — |
| T-FLOW-01 | 流量、流速、压力损失（Darcy-Weisbach） | ✓ | ✓ | — | — | — |
| T-SLOPE-01 | 坡度/每英尺落差/百分比 | ✓ | ✓ | ✓ | ✓ | — |
| T-TPL-01 | 1:1 缠绕模板（鱼嘴/马鞍/斜接/斜三通）可打印 | ✕ | ✕ | ✕ | 「打印分享」（ISO 图） | ✕ |
| T-ISO-01 | ISO 等轴测草图 + 3D 视图 | ✕ | ✕ | ✕ | ✓（订阅） | ✕ |
| T-UX-01 | 输入即算、记住上次输入 | ? | ? | ✓ | ? | — |
| T-UX-02 | 内置说明书 / 长按帮助 | ✓ | ✓ | — | — | — |
| T-UX-03 | Siri 快捷指令 | — | — | ✓ | — | — |
| T-UX-04 | 离线 | ✓（但订阅需联网校验） | ✓ | ✓ | ✓ | ✓ |
| T-LANG | 语言 | EN | EN | 30+ | EN | EN |
| T-PAY | 变现 | 订阅 $39.99/年 | 买断 $19.99 | 广告+去广告 | 订阅 $49.99/年 | 广告+去广告 |

## 3. 弱点（≥8 条，每条有证据）
1. **订阅**：Pipe Trades Pro 最近 40 条低星里 ≥25 条骂订阅（「Let me purchase」「Ill buy it once」「Used to be 25 to own permanently now it cost 40 just to use a year」）。
2. **离线校验失败**：「where I work I don't get service and it doesn't let me use it because it cannot verify I have a subscription」。
3. **换手机丢购买**：「since I got a new phone now the app doesn't work」「Already bought it on my old phone」。
4. **试用即扣费**：「charged $33.11 immediately after clicking to start the free trial」。
5. **尺寸上限**：「app only goes to 42 inch」—— 用户在做 48"。
6. **卡死/崩溃**：「Freezes up in the middle of using it」「started glitching out」。
7. **只有英文**：除 Pipe Fitting 外全部只有英文；Pipe Fitting 免费但带广告、无管材数据。
8. **没有模板**：所有在维护的 app 都不出 1:1 缠绕模板；唯一做马鞍模板的 Pipe Saddle Layout Calculator 2021 停更、★3.12。
9. **买断的那支（Pipe Calc Elite）功能停在「计算器」**：无模板、无 ISO、无法兰、无分享、只有英文，$19.99。
10. **要评分弹窗打扰**：「One star because pipe trades pro demanded a review」—— 我们的好评引导必须克制（铁律 13）。

## 4. 学什么、不学什么
- 学：Pipe Calc Elite 的数据完整度（7 材质、螺纹等级）；Pipe Fitting 的「输入即算 + 记住上次输入」；Spoolset 的「边输入边画图」；ISOFITTER 的「图上标注量测点」。
- 不学：订阅、试用即扣费、联网校验、强制评分弹窗、广告。
