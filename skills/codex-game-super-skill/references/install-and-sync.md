# 安装与多机同步

维护日期：2026-11-29。技能仓库为 [noobclaw/laura 的 codex-game-super-skill](https://github.com/noobclaw/laura/tree/main/skills/codex-game-super-skill)。本文件只说明技能的迁移和同步，不授予游戏项目的提交、发布或部署权限。

## 换电脑使用

在新电脑的 Codex 中发送：

```text
使用 $skill-installer，从 https://github.com/noobclaw/laura/tree/main/skills/codex-game-super-skill 安装完整技能到当前用户的技能目录，让其他项目也能调用。安装后核对 SKILL.md、references、scripts 和 agents 均已取得。
```

已有同名技能时，先比较本地与远端版本，保留本地修改的备份，再更新；安装器可能因目录已存在而停止，不代表下载安装失败。使用当前环境实际支持的用户级技能目录，不把某台机器的绝对路径写死。当前本机安装使用 `~/.codex/skills/codex-game-super-skill`；安装器的具体目录与可用性以新环境为准。

安装完成后，在下一轮对话调用 `$codex-game-super-skill`；未被发现时按该客户端提示刷新或重新打开会话。技能完整安装后不依赖本机临时研究目录，但运行引擎、反编译工具、生成工具和游戏工程仍需按任务另行准备；技能不是这些软件或游戏资料的安装包。

## 更新经验与 GitHub

1. 将经验归入现有参考文档，实测结果、推断、未验证方案分开；主 SKILL 只保留必要规则和按需入口。
2. 核对远端当前分支与本地差异，保留其他电脑或协作者的新内容。用户明确要求提交／同步后，才上传本技能相关变更。
3. 校验技能格式和相对链接。排除 `__pycache__`、第三方安装包、反编译输出、原版素材、个人研究附件和凭据。
4. 提交后读取远端分支与文件摘要，确认包含本次更新，并返回具体目录及提交链接。其他电脑要重新安装或更新才能取得新版本；本地修改不会自行上传。

## 准确描述同步状态

- 用户级技能：安装在某台电脑当前用户的技能目录，可跨该环境的项目调用。
- GitHub 同步：技能保存在上述仓库，可在其他电脑安装、审阅和更新。
- 账号云端自动同步：只有通过实际支持的账号管理入口配置，并核实状态后才算完成。登录同一账号、本地安装或 GitHub 推送都不能单独证明这一项。

官方说明：[Skills & Plugins](https://learn.chatgpt.com/docs/skills-and-plugins)、[Build skills](https://learn.chatgpt.com/docs/build-skills)。目录、管理入口与客户端能力可能变化，迁移时重新核对。
