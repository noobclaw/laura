# Web / Three.js 系统分工

来源核对日期：2026-11-28。以下链接为用户提供并经当次上游页面核对；接入策略为 Codex 本地适配，版本可能更新，实施时复核 peerDependencies 并锁定。

| 层 | 上游 | 实际用途与边界 |
|---|---|---|
| 渲染 | [Three.js](https://threejs.org/) | 相机、网格、材质、灯光、纹理、场景与资源释放；本身不包含完整游戏流程 |
| React 场景 | [React Three Fiber](https://github.com/pmndrs/react-three-fiber) | 用 React 组件组织 Three.js；官方说明 v9 与 React 19 配对，不混用 v8/React 19 |
| 物理 | [React Three Rapier](https://github.com/pmndrs/react-three-rapier) | React/R3F 场景下的刚体、碰撞与固定时间步；原生 Three.js 用对应 Rapier 核心，而非在两个引擎重复模拟 |
| 粒子 | [ThreeQuarks](https://github.com/Alchemist0823/three.quarks) | BatchedRenderer、ParticleSystem、发射器与生命周期；拾取、装箱、通关触发；限制粒子预算并释放 emitter/material |
| 后处理 | [postprocessing](https://github.com/pmndrs/postprocessing) | EffectComposer、RenderPass、EffectPass；控制泛光与色彩，不给文字 UI 和透明画面造成不可读/黑底；避免多个循环重复渲染 |
| 动画 | [Anime.js](https://github.com/juliangarnier/anime) | UI、数值对象与 Three.js 属性的时间线；V4 使用模块化 animate，不能照搬 V3 API；重触发时取消旧动画并回到准确静止值 |
| 辅助 | [drei](https://github.com/pmndrs/drei) | 按需使用相机、RoundedBox、模型/贴图辅助等；不能把 drei 当成独立游戏引擎；检查辅助功能是否拉取外部资源 |

## 集成记录

每个系统记录：锁定版本、入口文件、触发事件、可见效果、持久化影响、释放方式、测试证据。把“已安装”与“实际跑起来”分开。若用户要求全栈，则逐项完成并验证；无法实现的一项明确标为未完成，不以无用 import 充数。

默认架构建议（本地适配）：规则内核 → 命令/事件 → 场景适配 → 图形/动画/物理表现；账户与存档使用规则状态，不保存 React/Three 对象。装饰用物理与关卡判定用物理分别建层。现有整理或网格游戏可以保留确定性规则，给飞入、落箱、弹跳使用刚体。

构建时检查依赖是否共用一份 Three.js、React 与物理版本；产物附许可证及构建方法。选择 bundler 不影响用户已有的本地试玩 URL；避免为了开发工具破坏现有存档来源。
