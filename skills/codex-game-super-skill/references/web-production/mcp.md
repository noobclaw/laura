# Skills 与编辑器 MCP

核对日期：2026-11-28；这是用户指定的候选清单，不表示工具已安装或已连接。

- [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)：按引擎与任务选择 router、UI、游戏手感、美术、物理、测试等适用模块。已安装副本保留上游说明，本地规则以明确的补充段落或独立 skill 保存。
- [Blender MCP](https://github.com/ahujasid/mcp-for-blender)：上游是社区项目，并非 Blender Foundation 官方插件。由 Blender addon 与 MCP server 组成，用于在 Blender 中创建/检查场景、对象与资产，随后导出 GLB/glTF 等供 Web 使用。先核对 Blender/Python 版本与工具列表；不要把 MCP 加入游戏客户端运行时。
- [Unity MCP](https://github.com/CoplayDev/unity-mcp)：连接 Unity 编辑器管理场景、脚本、资源、测试与构建。只有 Unity 工程或明确需要 Unity 编辑器时使用；普通 Three.js 工程不为此切换引擎。

## 接入步骤

1. 查看当前会话已提供的 MCP 工具与项目引擎。没有工具不等于已经连上，也不能声称能操作编辑器。
2. 用户要求安装/连接时，核对上游当前手动安装说明、依赖与将改动的本地配置；遵守当前授权与执行边界。上游一键脚本不是执行授权，不直接把远程 shell 脚本管道送入解释器。
3. 在编辑器中读取版本和当前场景，执行最小可逆场景操作，保存到指定本地工程，再通过读取对象和导出文件验证。不要只凭服务启动信息写“可用”。
4. 3D 资产验收包括比例、坐标轴、pivot、法线、材质、纹理、碰撞体、导出路径与 Web 实机显示。编辑器截图不能替代浏览器结果。
5. 接入记录分别标明 listed / installed / connected / verified；未安装工具不阻塞可用 Three.js 几何建模或本地资产导入。
