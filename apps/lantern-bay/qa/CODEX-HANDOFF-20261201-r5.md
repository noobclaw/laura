# Codex R5 交接 · 2026-12-01

基线：先 `git fetch origin`，再显式 fetch `refs/heads/claude/lantern-bay-qa:refs/remotes/origin/claude/lantern-bay-qa` 并 merge，fast-forward 至用户指定的 `7862980`。此 checkout 默认 fetch 只更新 main，不能把第一次“Already up to date”当成 QA 分支已同步。

## UX-13～UX-17

- 航线：左上只保留返回；章节切换与章名居中、同一行，位于标题下方。首章不创建上一章按钮，末章不创建下一章按钮；十站内容、顺序、回玩和出发映射保留。
- 设置：三组标题由22增至26 px（720基准），上24、下8 px间距，沿用原次级色；列表随内容增长可滚动。
- 焦点提示：新增 `input_focus.gd`，根据键盘／手柄与触控／鼠标按下切换提示；`harbor_button` 和全部 `harbor_toggle` 共用。保留 `focus_mode` 和键盘导航，不通过移除焦点解决外观问题。只是重绘，不消费输入或改变按钮回调。
- 首页：场景只留签到和建设，删除重复航线图示；底部航线可点，首页共8个可点控件。签到红点保留原直径16 px、无闪烁。
- 建设：当前建筑名与状态合为一行；0／1／2星分别显示码头还差2星／还差1星／可建造。星够保留建设红点，后续建筑与全部完成状态也有对应文字。新增4键覆盖全部10语言；为德语码头使用短名Steg。首页不再显示0/3，建设面板保留三个建筑的完成状态。

## 旧测试适配逐条记录

| 文件／断言 | 修改 | 等价行为保留 |
|---|---|---|
| `validate_navigation`／`home-route-button-opens-voyage` | 从已删除的 `controls.voyage` 改点底部 `controls.nav_route`。 | 仍用真实指针输入验证打开航线，后续切章和返回断言不变。 |
| `validate_codex_r3`／`click_control`（评分、反馈等行） | 点击前若处于 ScrollContainer 内，先 `ensure_control_visible` 并等待布局。 | 加大分组间距后短屏必须滚动；评分未发布说明、发布后链接与独立反馈的全部断言保留，仍为真实点击。 |
| `validate_codex_r4`／`*-toggle-row-no-shrink` | 26px行文字筛选排除命名 `SettingsSection_*` 的组标题。 | 标题现在也是26px，但不是88px触控行；原行高／字宽门槛不变。新R5逐组量标题字号、24px上间距、8px下间距和次级色。 |
| `validate_codex_r4`／截图位置 | 输出移至 `qa/results/codex-r4-regression/` 并加入针对性忽略。 | 不覆盖已提交的历史R4截图；本轮证据统一在 `qa/evidence/codex-r5/`。 |

## 证据与保护范围

- 截图：zh/de ×390×844/720×1280，每组10张，共40张；文件与项目对应关系见 `evidence/codex-r5/README.md`。
- R5专项：三种首页资源状态、首中末章、实际切章／返回、分组几何、鼠标点击、Tab焦点、Space激活、触控来源切换／模拟鼠标，以及10语言×4章节×4建设状态的文本适配。
- 保护对照：`evidence/codex-r5/invariance-report.json`，28项全部通过。13个规则／数据文件、12个业务函数、Claude的 `_title_clear_of_corner` 及全部既有翻译值未变；拉取的ASCII撇号修复保留。新文字字体覆盖检查无缺字，无须重做字体。
- 精确尺寸图来自真实Godot GL桌面窗口和隔离存档夹具，不是实体手机或真人通关。触控夹具显式注入ScreenTouch及模拟鼠标流，因为Viewport注入不经过OS触控转鼠标适配；该原生适配器与真机触控仍待验。用户存档未用作测试。
- 本轮没有新iOS／TestFlight上传，不把源码、截图或本地回归当作测试组已收到新包。

状态：UX-13～UX-17已修待複驗。完整回归结果见 `results/summary.json`，R5专项见 `results/codex-r5-report.json` 和证据目录的 `receipt.json`。

最终本地回归：18组／1939项全部通过，其中R5专项376项；40张精确尺寸截图已逐组目视复查。命令：`python3 tools/run_acceptance.py --godot <Godot-4.4.1>`。原Claude两个回归断言也通过；字体覆盖检查无缺字，`git diff --check`通过。
