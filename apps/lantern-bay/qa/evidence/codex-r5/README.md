# R5 修后截图索引

日期 2026-12-01，合并基线 `7862980`，Godot 4.4.1 OpenGL 桌面窗口真实渲染。

每组前缀为 `zh-390x844-`、`de-390x844-`、`zh-720x1280-`、`de-720x1280-`。每组 10 张，共 40 张 PNG；`receipt.json` 列出实际尺寸和断言，`image-hashes.json` 为图像摘要。

| UX | 文件后缀 | 状态／检查 |
|---|---|---|
| UX-13 | `UX13-route-chapter1.png`、`UX13-route-chapter2.png`、`UX13-route-chapter4.png` | 首章无上一章，末章无下一章，章节名与有效箭头同行；左上仅返回；真实指针切章和回首页。 |
| UX-14 | `UX14-UX15-settings-mouse.png`、`UX14-settings-bottom.png` | 三组标题 26 px，上间距24、下间距8（720基准）；第二张补充短屏底部滚动状态。 |
| UX-15 | `UX14-UX15-settings-mouse.png`、`UX15-settings-keyboard-tab.png`、`UX15-settings-touch.png` | 鼠标点击无框，Tab 后有框，触控输入切回无框；Space 激活及原开关保存仍有效。 |
| UX-16／17 | `UX16-UX17-home-stars0.png`、`UX16-UX17-home-stars1.png`、`UX16-UX17-home-stars2.png` | 0星／1星／2星够建；仅底部航线；首页8个可点；建筑名、精确所缺星数、可建造及红点。 |

截图由隔离存档夹具控制星数、章节和日期，不是用户真实进度或真人通关。鼠标、Tab、Space 使用 Viewport 输入；触控测试注入 ScreenTouch，并显式补充 OS 通常产生的模拟鼠标流，未验证原生 OS 触控适配器或实体手机。没有直接发射 `pressed`／`toggled` 信号来代替这些输入测试。

`invariance-report.json` 比较受保护业务文件、业务函数、Claude 标题避让函数和全部旧翻译值；不修改玩法、数值、奖励、存档、日键或既有撇号修复。状态：已修待複驗。尚无新的 iOS／TestFlight 包。
