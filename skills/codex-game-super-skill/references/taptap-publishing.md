# TapTap 中国站小游戏发布经验

本地 Codex 适配，来源为 2026-12-05《柴柴花园》H5 发布草稿操作及 TapTap 官方文档。平台规则可能调整，每次正式上架以当前官方文档和目标后台字段为准。

## 判断包体形态

- 核对应用实际支持的包体类型。TapTap H5、普通 Tap 小游戏和 APK/TapPlay 各有上传入口和运行时。现有 Web 成品可沿用 H5 包体路径，按总入口规则处理新制作及正式重写的引擎选型。
- H5 上传 ZIP 根目录只放一个游戏目录，目录下直接有 index.html。测试解压后的成品，核对相对资源路径、移动端首屏、默认简体中文、核心玩法及本地存档。竖屏游戏在后台创建版本时明确选「竖屏」，本案例弹窗默认选横屏。
- 离线 IAA 项目在后台区分「核心玩法需要联网服务」「应用内付费」与广告变现。核心玩法离线且无内购时按实际情况填写，广告播放依赖平台和网络。激励视频验证正式广告位、完整观看才发奖、提前关闭不发奖及加载失败回退。首次体验限制以当前审核规范为准。广告代码就绪与广告位启用、客户端实播和发奖是独立状态。

## 素材准备与验收

| 槽位 | 规格和制作重点 |
| --- | --- |
| 游戏图标 / Logo | 方图至少 512×512，JPG/PNG。用代表性角色或标记填满背景，避免白底、黑底、透明底和自行切圆角。 |
| 首页横版宣传图 | 1920×1080、16:9，JPG/PNG，≤2 MB。只保留游戏名或 Logo，用实际游戏角色、棋盘、道具等组织满幅构图，避免大面积空白、遮挡蒙层、水印和导流。 |
| 方形宣传图 | 1440×1440，JPG/PNG，≤2 MB。针对方形重新排版，检查名称和主视觉完整。 |
| 实机截图 | 至少 3 张，单张 ≤2 MB，官方指引标注不低于 1280×720，竖版采用对应方向并保持一致。用清晰的真实画面展示不同玩法，优先把代表性棋盘画面排在前面。 |
| 实机录屏 | 竖版 9:16、至少 720×1280，横版 16:9、至少 1280×720。MP4，H.264 或 H.265，小游戏指引上限 500 MB。后台案例要求至少 15 秒、前 5 秒进入核心玩法、核心演示持续至少 10 秒。直接全屏录制，避免黑边、设备框、画中画、额外字幕和人声。 |
| 宣传片 | 单独制作横版 16:9，至少 1280×720，推荐 1920×1080，至少 15 秒，H.264/H.265。开头直接展示实机玩法，后续用独立剪辑和游戏美术收尾。竖屏游戏可用自有美术填满横版两侧，保留中间实机画面的完整性。后台要求成片与实机录屏内容避免高度雷同。 |

上传前实际打开图片和视频抽帧，核对尺寸、编码、时长、裁切、文字、首屏和画面遮挡。给素材分配正确槽位并核对「首页推荐」标记。普通首页推荐展示与仅面向编辑推荐游戏的 1920×1280 专用图走不同流程，后者按官方指引处理。素材达标只代表具备提交条件，实际曝光及审核由平台决定。

### 2026-12-06 素材制作经验

- 按后台核对该渠道的正式游戏名称。中文宣传图只保留游戏名，标题按题材设计成完整游戏 Logo。《收纳日子》的用户验收通过版本采用圆胖字、统一轮廓、小熊耳朵和收纳盒。先在约 320px 宽预览字形和主题，再导出成品。
- 横版与方版分别构图，用游戏场景和道具填满四周。保留小尺寸下清晰的主视觉，避免厚重蒙层、纯色大空块、拉伸、黑白边和主体裁切。方版保留同款 Logo 并重新摆放主体。曾遇生成器方图实际为 1254×1254，上传时须选已经验明像素的 1440×1440 成品 JPG。用 sips 或等效工具读取实际文件尺寸与字节数。
- 商店图标与 App 安装图标独立核对。Godot 项目同时检查项目图标、各平台导出覆盖项和分享卡片。改完源码后将安装包重新构建和安装验证记录为单独状态。
- 宣传片和实机视频分别交付。实机优先连续录制并保持原生比例。使用已有片段剪接、改用其他语言版本素材或裁切时，在交付中如实说明。视频从首帧、中间到结尾抽检，核对视频和音频都及时结束。
- 按用户偏好在桌面创建正式游戏名的同名目录，图标、双尺寸宣传图、实机截图、宣传片和实机视频集中放入。保留旧版本，向用户提供像素已验证的成品路径。GitHub 上传、TapTap 草稿绑定与提审分别核对。
- 国际站的官方规格、APK 路径和拒审流程见 全局 Skill 的《TapTap 国际站发布与拒审整改》（`taptap-io-publishing.md`，本分支未附）。

## 发布草稿实操

- 确认 Chrome 打开的是正确厂商、游戏和版本草稿。从现有内容填写名称、类型、简介、首页推荐语及可核实的其他字段。资质、权属、隐私和财务信息按实际材料填写。
- 批量上传后等识别完成，看草稿里的字段和数量。该案例传入 7 张图片，后台只自动填入 2 张宣传图和 4 张截图。512 图标留在素材库，需从「游戏图标」独立选择并确认。上传视频后也要在对应的「宣传片」或「游戏实机录屏」槽位选择文件并确认。
- macOS 文件选择器可用「前往文件夹」跳到素材目录。若粘贴后路径未变化，读取路径输入框并通过支持的界面操作设置值，提交前核对选中文件名。
- 包体上传后等解析成功，核对包体类型、方向及 ID，再按任务授权创建版本。最后检查实际绑定的素材、包体和「已自动保存」状态。区分素材库收录、草稿绑定、创建版本、客户端自测、提审及上线。案例已保存草稿并创建竖屏 H5 版本，正式广告实测、提审和上线仍待完成。

<a id="android-webview"></a>

## TapTap H5 与安卓 WebView 兼容性避坑规范（2026-12-14《暴走割草机》V1.0.2 复盘）

本地项目复盘，适用于 TapTap 中国站 H5 离线包。V1.0.1 → V1.0.2 的实现可对照 `apps/liberty-mower/` 下的 `tools/build_taptap.py`、`tools/taptap/esb.mjs` 和 `src/platform/{tap-boot,render-lazy,host-taptap}.js`。以下为项目出包与验收规则。机型范围和耗时来自本次排查，具体故障须用对应设备的诊断报告确认。

### 1. 按实际内核、GPU 和内存排查

iOS 和部分新安卓能启动，仍要测存量安卓。案例中的 iOS 走较新的系统 WKWebView，支持 Metal 后端的 WebGL2。国内部分安卓缺少 Google Play 对 Android System WebView 的自动更新，华为、荣耀、OPPO、vivo、小米等存量设备可能仍用出厂 Chromium 75～98。即使系统版本接近，GPU 驱动、可用内存和 32 位地址空间也会影响启动。先采集实际 UA、协议和图形能力，再定位脚本解析、资源加载或渲染阶段，避免仅凭品牌判断。

### 2. 经典脚本、ES2017 和构建期语法检查

- 最终 H5 包禁用 `<script type="module">` 和运行时 `import()`。在 `file://` 或经 `shouldInterceptRequest` 拦截的容器里，模块可能因 CORS 或 MIME 校验失败。入口和分包统一使用 `format: 'iife'`、`target: 'es2017'`。延迟加载时动态创建经典 `<script src="c-xxx.js" async>`，在加载成功后核对约定的全局导出再初始化。
- 出包脚本用 Acorn 对最终 HTML 中每段内联脚本及包内全部外部 `.js` 执行 `acorn.parse(code, { ecmaVersion: 2017, sourceType: 'script' })`，报错即阻断构建并注明文件和位置。Chrome 80 以前解析 `?.`、`??` 可能直接抛出 `SyntaxError`。无绑定的 `catch {}` 也超出 ES2017，须转译。单独扫描模块标签，避免只检查主包。

### 3. 首脚本补齐缺失 API，首屏样式和字体可离线加载

- 在 `<head>` 首脚本最顶部、任何依赖执行前挂载第 6 条监听并按能力补齐 `globalThis`、`WeakRef`、`FinalizationRegistry`、`CanvasRenderingContext2D.prototype.roundRect` 和 `crypto.randomUUID`。检查 Three.js r163+ 项目的实际依赖，本例 r187 在初始化及几何体缓存中直接调用弱引用 API，Chrome <84 可能抛 `ReferenceError`。强引用和空注册表仅能临时兼容，必须显式释放缓存和图形资源。Chrome 84～98 仍缺 `roundRect`（99 起支持），HUD 绘制圆角血条可能每帧抛 `TypeError`。非安全上下文可能缺 UUID 接口，回退使用 `crypto.getRandomValues`。
- 构建时同时查 `src=` 和 `href=`，禁止残留 `fonts.googleapis.com` 等外部样式表。境外请求在 TCP 建连无响应时可能阻塞首屏和后续脚本 60～120 秒。字体内嵌并设 `font-display: swap`。全屏遮罩和画布先写 `top:0;right:0;bottom:0;left:0`，再写 `inset: 0`（Chrome <87 忽略简写）。使用 `:has()` 或 `color-mix()` 必须有基础样式回退。

### 4. 去除装饰性 WASM，按需创建 3D 模型

确认战斗和碰撞不依赖该物理库后，仅在小游戏构建中用轻量空桩替换装饰碎块物理，回归战斗和碰撞判定。本例移除约 4.34 MB 的 Rapier3D Base64 WASM，3D 分包从约 5.33 MB 降到 0.997 MB，减少低内存和 32 位设备在 Base64 解码与 `WebAssembly.instantiate` 时阻塞或 OOM 的风险。用惰性 getter 按需创建程序化模型和 `InstancedMesh`，首屏只预热少数可见基础模型。禁止模块加载时批量生成上百个模型或同步执行全场景 `renderer.compile(scene, camera)`。

### 5. WebGL2 初始化、后处理和上下文丢失均须有退路

- `WebGLRenderer` 首试 `powerPreference: 'high-performance'`，失败后移除该参数，按默认配置重试。仍失败则显示诊断卡。
- `EffectComposer` 检测 `EXT_color_buffer_half_float` 和 `EXT_color_buffer_float`，两者都没有时回退到 `THREE.UnsignedByteType`，在 Mali、PowerVR 等设备上复测全特效黑屏。
- `webglcontextlost` 后先等待恢复。若仍需 `location.reload()`，先在 `sessionStorage` 写入并读回标记，每个会话最多自动重载一次。标记存在或存储不可用时停止自动重载，显示手动重试入口，避免显存不足时每 4 秒无限重刷。

### 6. 以可操作为加载终点，任何启动失败都能自诊断

- UI 和 3D 分包均初始化完成、主开始按钮真正可点击后，进度才到 100% 并淡出。验收时立即点击进入第一局，排除进入首页后仍显示「加载中…」。
- 最早期监听全局 `error`（捕获阶段覆盖脚本资源加载失败）和 `unhandledrejection`。3D 脚本请求及初始化都要处理 `.catch`，不得吞错。启动 15 秒仍未就绪时显示诊断，3D 脚本请求 20 秒超时。已知错误立即展示，不能等到超时。
- 中文诊断卡显示错误阶段与详情、UA、WebGL2/WebGL1 支持、GPU 渲染器、屏幕尺寸、DPR、RAM、协议及重载按钮，取不到的值标为未知。设置页连点 5 次版本号应显示本次启动各阶段耗时与资源报告，包括分包大小、已建模型数和画质。
- 用最终 ZIP 复查离线冷启动、慢加载、分包缺失、全特效、上下文连续丢失和诊断入口。分别记录构建检查、模拟测试与 TapTap 真机结果，未测机型单列。

兼容性数据核对（2026-12-14）见 MDN 的 [WeakRef](https://developer.mozilla.org/docs/Web/JavaScript/Reference/Global_Objects/WeakRef)、[FinalizationRegistry](https://developer.mozilla.org/docs/Web/JavaScript/Reference/Global_Objects/FinalizationRegistry)、[roundRect](https://developer.mozilla.org/docs/Web/API/CanvasRenderingContext2D/roundRect) 和 [inset](https://developer.mozilla.org/docs/Web/CSS/inset)。

## 官方来源

- [小游戏宣发物料指引](https://developer.taptap.cn/minigameapidoc/quick-start/guide/game-publish/material/)
- [游戏物料要求](https://developer.taptap.cn/docs/store/release/publish/material/)
- [TapTap 游戏审核规范细则](https://developer.taptap.cn/docs/store/release/publish/agree/)
- [H5 游戏广告接入指南](https://developer.taptap.cn/minigameapidoc/quick-start/mcp-guide/ad-integration-guide/)
- [小游戏广告审核规范](https://developer.taptap.cn/minigameapidoc/tap-operation/operation-standards/minigame-ad-policy/)
- [包体管理与自测](https://developer.taptap.cn/v3/cli/skills/taptap-package-management/)
