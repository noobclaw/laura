# Web 小游戏引擎选择

2026-11-28 核对。下表是本地工程判断，不是上游性能承诺；实施时核对当前版本、许可证、平台文档和实际测量。

| 任务 | 可选路线 | 决策理由与验证 |
|---|---|---|
| 纯 2D 消除、整理、卡牌、轻量动作 | Phaser | 自带游戏组织能力，适合 2D 游戏；先实测包体、输入和纹理预算。不要只为粒子把整个项目迁至 Three.js。 |
| 大量 2D 精灵，规则与工具链已有 | PixiJS | 以渲染为主，自行配置场景、输入、音频、存档与游戏流程；不是完整游戏引擎。 |
| 需要自定义 3D、2.5D 与 Web/React UI 集成 | Three.js；React 项目可配 R3F | 按需组合物理、动画和资源系统。非 React 项目不强行引入 React。 |
| 浏览器优先的完整 3D 场景与交互 | Babylon.js、PlayCanvas | 评估编辑器、材质、动画、物理、调试和部署流程，先制作代表性场景，不仅比较星数。 |
| 需要编辑器协作、2D/3D 与多端发行 | Cocos Creator、Godot、Unity | 根据目标渠道、团队语言、导出兼容性和首屏预算选型。原生版性能不能当成 Web 版实测；Web 与小游戏容器的 SDK、WASM、图形 API、线程、存储和平台支付分别核实。 |

整理类常用两条路线：2D 精灵配精确命中与遮挡；或真实 3D 模型配光照和挑选。混合方式也可行：2.5D 主盘面保持规则稳定，只给装箱、奖励等表现使用 3D/刚体。不存在适合所有小游戏的固定最佳栈。

交付前写清：所选引擎及理由、未选择方案的主要代价、当前可见效果、最低可玩配置与未验证平台。用户只要求提升画面时，不自动迁移引擎。

## 官方资料

- Phaser 为 2D HTML5 游戏框架：[What is Phaser](https://www.phaser.io/oss/docs/phaser/getting-started/what-is-phaser)。
- PixiJS 以 2D 渲染为主：[PixiJS](https://pixijs.com/)。
- Three.js 材质与渲染：[MeshStandardMaterial](https://threejs.org/docs/pages/MeshStandardMaterial.html)。
- Babylon.js 的图形与引擎功能：[Specifications](https://www.babylonjs.com/specifications/)。
- PlayCanvas 编辑器与运行时：[User manual](https://developer.playcanvas.com/user-manual/)。
- Godot Web 导出条件与移动端限制：[Exporting for the Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)。
- Unity Web 支持与限制：[Web](https://docs.unity.com/en-us/engine/6000.6/manual/platform-specific/webgl)。
- Cocos Creator 平台资料：[Manual](https://docs.cocos.com/creator/manual/en/)。
