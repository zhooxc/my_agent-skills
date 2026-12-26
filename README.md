# my_agent-skills

DeepSeek Harness（DSH）个人 Skill 仓库：存放可在多设备、多会话复用的 Skill。
每个 Skill 即一个目录（含 `SKILL.md`），遵循 DSH 本地 Skill 规范（kebab-case 目录名）。

## 目录

```text
my_agent-skills/
  skills/
    obsidian-knowledge-save/      # 知识库保存 + 检索：按库规约写入（类型/证据状态/索引），检索指南在 references/retrieval-guide.md
    omnicom-serial/        # Windows 原生驱动 OmniCOM：CLI 收发/session/传输 + 窗口兜底（1.1.7 实机验证）
    win-omnicom/           # Linux 侧经 WinLinuxBridge 操作 OmniCOM（待按 1.1.7 实机复测）
  docs/
    BRANCHING.md           # 分支管理规范（必读）
```

## Skill 一览

| Skill | 用途 | 来源 |
| --- | --- | --- |
| `obsidian-knowledge-save` | 一个 Skill 两个模式：**保存**——从当前任务/对话提炼可复用知识，按 `type`/`status`、适用条件、YAML 元数据与索引规约存入 `D:\Ian.ZHAO\Documents\Quectel_MCU`；**检索**——按 `references/retrieval-guide.md` 查笔记、核对证据与适用条件、处理冲突并引注路径。Linux 经 `wlt` 桥中转，Windows 原生访问 | 本仓库 `skills/obsidian-knowledge-save/` |
| `omnicom-serial` | Windows 原生操作 OmniCOM 1.1.7：端口枚举、send/expect、session 脚本、X/Y/ZMODEM、DTR/RTS 复位、`log`/`screen`/`stats`、窗口兜底（截图/点击/粘贴/按键）；带 `oc.py` 包装与 `regress-windows.ps1` 自检（实机 27/27） | 本仓库 `skills/omnicom-serial/` |
| `win-omnicom` | 在 Linux 侧经 WinLinuxBridge 操作 OmniCOM：发现端口/窗口、收发/monitor/session、传文件、DTR/RTS、GUI 兜底（**待按 1.1.7 实机复测**） | 本仓库 `skills/win-omnicom/SKILL.md` |

## 安装（取用）

全局生效（推荐，当前三个 Skill 的存放方式）：

```bash
# 本机实测路径（DSH 用户级根为 ~/.agents/skills，全机共享）
cp -r skills/obsidian-knowledge-save      ~/.agents/skills/obsidian-knowledge-save/
cp -r skills/omnicom-serial               ~/.agents/skills/omnicom-serial/
cp -r skills/win-omnicom                  ~/.agents/skills/win-omnicom/
# 老式根 ~/.dsh/skills 同样可用，两者不要同名重复装
```

> 旧名 `obsidian-vault-save` 已在 v0.4.0 更名为 `obsidian-knowledge-save`；v0.4.0 拆出的 `obsidian-knowledge-retrieve` 已在 v0.5.0 合并回 `obsidian-knowledge-save/references/retrieval-guide.md`。升级时移除 `~/.agents/skills/obsidian-vault-save` 与 `~/.agents/skills/obsidian-knowledge-retrieve`，避免旧条目或重复同主题 Skill 并存。

装完自检（以 `omnicom-serial` 为例）：

```powershell
# frontmatter 有 name/description，skill 工具能按名加载，base directory 指向该目录
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.agents\skills\omnicom-serial\scripts\regress-windows.ps1"
```

仅当前项目生效：

```bash
mkdir -p <projectRoot>/.dsh/skills
cp -r skills/<name> <projectRoot>/.dsh/skills/<name>/
```

DSH 本地 Skill 发现优先级：`project-dsh (.dsh/skills)` > `user-dsh (~/.dsh/skills)`；用户级根还有 `~/.agents/skills`（本机实测生效）。
同名 Skill 以高优先级目录的为准。

## 分支管理（摘要）

- `main`：稳定可发布分支，只接受从 `dev` 的 PR，不直接 push。
- `dev`：集成分支，日常合入点。
- `feature/<scope>-<short>`：新 Skill / 大改从 `dev` 切，改完 PR 回 `dev`。
- `hotfix/<issue>`：线上 Skill 坏了从 `main` 切，修完同时合回 `main` + `dev`。
- 发布：`main` 上打 tag（`v0.1.0` 起，semver），每个 Skill 目录变更在 PR 里写明验证步骤。

完整规范见 [docs/BRANCHING.md](docs/BRANCHING.md)。
首次在 GitHub 建库后，请按该文档把 `main` 设为默认分支并打开分支保护（`docs/BRANCHING.md` 有截图路径级步骤）。
