# my_agent-skills

DeepSeek Harness（DSH）个人 Skill 仓库：存放可在多设备、多会话复用的 Skill。
每个 Skill 即一个目录（含 `SKILL.md`），遵循 DSH 本地 Skill 规范（kebab-case 目录名）。

## 目录

```text
my_agent-skills/
  skills/
    obsidian-knowledge-save/      # 从对话提炼可复用知识，按库规约（类型/证据状态/索引）存入 Windows Obsidian 仓库
    obsidian-knowledge-retrieve/  # 检索知识库：按适用条件与验证状态取用并引注笔记路径
    omnicom-serial/        # Windows 原生驱动 OmniCOM：CLI 收发/session/传输 + 窗口兜底（1.1.7 实机验证）
    win-omnicom/           # Linux 侧经 WinLinuxBridge 操作 OmniCOM（待按 1.1.7 实机复测）
  docs/
    BRANCHING.md           # 分支管理规范（必读）
```

## Skill 一览

| Skill | 用途 | 来源 |
| --- | --- | --- |
| `obsidian-knowledge-save` | 从当前任务/对话提炼可复用知识，按 `type`/`status`、适用条件、YAML 元数据与索引规约存入 `D:\Ian.ZHAO\Documents\Quectel_MCU`；Linux 经 `wlt` 桥中转，Windows 原生直写 | 本仓库 `skills/obsidian-knowledge-save/SKILL.md` |
| `obsidian-knowledge-retrieve` | 把知识库当成本地、证据感知的知识来源：按任务检索、核对 `type`/`status` 与适用条件、谨慎处理冲突并在回答中引注笔记路径 | 本仓库 `skills/obsidian-knowledge-retrieve/SKILL.md` |
| `omnicom-serial` | Windows 原生操作 OmniCOM 1.1.7：端口枚举、send/expect、session 脚本、X/Y/ZMODEM、DTR/RTS 复位、`log`/`screen`/`stats`、窗口兜底（截图/点击/粘贴/按键）；带 `oc.py` 包装与 `regress-windows.ps1` 自检（实机 27/27） | 本仓库 `skills/omnicom-serial/` |
| `win-omnicom` | 在 Linux 侧经 WinLinuxBridge 操作 OmniCOM：发现端口/窗口、收发/monitor/session、传文件、DTR/RTS、GUI 兜底（**待按 1.1.7 实机复测**） | 本仓库 `skills/win-omnicom/SKILL.md` |

## 安装（取用）

全局生效（推荐，当前四个 Skill 的存放方式）：

```bash
# 本机实测路径（DSH 用户级根为 ~/.agents/skills，全机共享）
cp -r skills/obsidian-knowledge-save      ~/.agents/skills/obsidian-knowledge-save/
cp -r skills/obsidian-knowledge-retrieve  ~/.agents/skills/obsidian-knowledge-retrieve/
cp -r skills/omnicom-serial               ~/.agents/skills/omnicom-serial/
cp -r skills/win-omnicom                  ~/.agents/skills/win-omnicom/
# 老式根 ~/.dsh/skills 同样可用，两者不要同名重复装
```

> 旧名 `obsidian-vault-save` 已在 v0.4.0 更名为 `obsidian-knowledge-save`；升级时先移除 `~/.agents/skills/obsidian-vault-save`，避免两个同主题 Skill 并存。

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
