---
name: obsidian-vault-save
description: "Summarize the current answer into markdown and save it to the Obsidian vault D:\\Ian.ZHAO\\Documents\\Quectel_MCU per vault routing, naming, tags and index rules. On Linux hosts the vault is reached through the WinLinuxTunnel (wlt) bridge; on Windows hosts it is written natively."
---

# Save current answer to Obsidian Quectel_MCU vault

Summarize the **latest valid assistant reply** in this session into one note under `D:\Ian.ZHAO\Documents\Quectel_MCU`.

Detect host side first, then act:

| Side | How to write |
| --- | --- |
| **Linux** | Vault is not local; bridge via WinLinuxTunnel (`wlt`). |
| **Windows** | Write natively. Do **not** call `wlt`. |

Vault folder names, Chinese filenames, and tag values below are **literals** — keep them exactly as written.

## 0. Preconditions (every run)

### 0.1 Detect side

**PowerShell / `pwsh`** (no `uname` in pure PS):

```powershell
$win = ($env:OS -eq 'Windows_NT') -or $IsWindows
# True  → §0.3 Windows
# False → §0.2 Linux
```

**bash**:

```bash
uname -s
# Linux → §0.2; MINGW*/MSYS*/CYGWIN*/NT* → §0.3
```

On Windows prefer native `pwsh` (real `C:\...` paths, `$env:NAME`). Wrap with `powershell.exe -NoProfile -Command "$1"` only when the tool is bash. There is no `DSH_PLATFORM`; `DSH_HOME` / `$env:USERPROFILE` locate dirs only — they do not detect OS.

### 0.2 Linux (`wlt` bridge)

```bash
WLT=~/wlt/linux/wlt   # or `wlt` if aliased
"$WLT" status
# Require: agent ok / control UP / user UP / rules in sync. Else stop and fix the bridge.
```

PowerShell adapter (all later `PS '...'` calls use this; `--json` field `out` is stdout):

```bash
PS() { "$WLT" run --json --exe powershell -- -NoProfile -Command "$1" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("out",""), end=""); print(d.get("err",""), end="", file=sys.stderr)'; }
```

Vault reachability:

```bash
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; Test-Path -LiteralPath "D:\Ian.ZHAO\Documents\Quectel_MCU"'
# Must print True
```

### 0.3 Windows (native)

In `pwsh`:

```powershell
[Console]::OutputEncoding=[Text.Encoding]::UTF8
Test-Path -LiteralPath 'D:\Ian.ZHAO\Documents\Quectel_MCU'   # Must be True
```

Bash-only fallback:

```bash
PS() { powershell.exe -NoProfile -Command "$1"; }
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; Test-Path -LiteralPath "D:\Ian.ZHAO\Documents\Quectel_MCU"'
```

### 0.4 Hard rules (both sides)

- Write `.md` notes only. Never touch `.obsidian/`. Tell the user to refresh with `Ctrl+R`.
- Create only — never delete, rewrite body, or rename archived notes.
- Basename uniqueness across the vault. Check before and after write (§3, §4).

## 1. Extract source answer

- Source = latest complete assistant reply relevant to the user's question.
- Capture: conclusion first, symptom, hardware/module, SDK/firmware branch+version, repro steps, key log excerpts, attempted fixes, verification status. Label **verified / inferred / TODO**.
- Redact: accounts, passwords, tokens, keys, sensitive log spans — keep conclusions only; never exfiltrate secrets.

## 2. Route to folder

| Path | When |
| --- | --- |
| `00-收件箱/` | Unclear; note "pending classify" |
| `10-日常/` | Daily notes, todos |
| `20-模组/<module>/` | FCM360W · FCM362K · FCM962K · FCMH65D · FGM840R · RTL8721F |
| `30-客户项目/<customer>/` | 海尔 · 迪奇普 · 光鉴 · 鼎匠 · EDV · 芯云 · 图力换 · 宏天微 · 顾家 |
| `40-流程与工艺/<Git\|编译与环境\|烧录与产测>/` | Git, build env, flash/factory test |
| `50-参考资料/<主题索引\|芯片与手册\|通用>/` | Cross-module topics, datasheets |
| `99-attachments/` | Images/logs/code only; cite with `![[name]]` or relative path |

Nav pages (light jumps, not a substitute for sub-indexes): `10-日常/日常 导航.md`, `20-模组/模组 导航.md`, `30-客户项目/客户项目 导航.md`.

Order:

1. JIRA/FAE id (e.g. `FAE-254544`, `220412`) → still route by module/customer; put the id in the filename (§3).
2. Module keyword → `20-模组/<module>/`. Module + customer → pick the more specific side; cover the other with a `客户/` tag + index link; explain in the report.
3. Pure process (build/flash/Git) → `40-流程与工艺/`; pure reference → `50-参考资料/`.
4. Daily/todo → `10-日常/`.
5. Else → `00-收件箱/`.
6. New notes are covered once they land in a sub-index. Edit a nav page only when adding/renaming a subfolder or index page (read first, append one line, leave other lines alone).

## 3. Naming and frontmatter

Filenames use a short **Chinese** problem phrase (vault convention):

- General: `<Chinese brief>.md`. Include module in the name when needed for uniqueness, e.g. `AT指令（FCM962K）.md`, `连接32字符热点名称失败.md`, `R03分支SPI问题.md`.
- **JIRA required**: `<JIRA-id>（<Chinese brief>）.md`, e.g. `FAE-254544（FCM962K IPC USB固件主控DHCP获取IP失败）.md`. Extract from reply or user question; ask if missing — never invent.
- Daily: `YYYY年MM月.md`. Todo: `To-Do List YYYY-MM-DD.md` (legacy; keep as-is).
- **No duplicate basenames.** Pre-check (same PS on both sides):

```bash
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-ChildItem -LiteralPath "D:\Ian.ZHAO\Documents\Quectel_MCU" -Recurse -File -Filter "<basename>.md" | ForEach-Object { $_.FullName }'
```

On collision, suffix with module or date (`xxx（FCM962K）.md`, `xxx-2026-11-25.md`) and note it in the report.

Frontmatter (keep this shape; no `onenote-id`):

```yaml
---
tags: [模组/FCM962K, 客户/海尔, 主题/休眠与低功耗]
created: 2026-11-25
source: DSH问答总结
jira: FAE-254544
---
```

- Always add `模组/` from the target folder. Add `客户/` for customer-project notes. Add up to 3 `主题/` from body: AT指令 · OTA与升级 · SPI与I2C外设 · WiFi连接与配网 · git与版本 · 休眠与低功耗 · 内存与资源 · 加密与安全 · 编译与构建.
- Omit `jira` when not a JIRA note. Never invent tag values.

Body template (sections in order):

1. Same frontmatter as above (`tags` / `created` / `source`; optional `jira`)
2. `# <title matching filename>`
3. Blockquote: `Source: session Q&A summary; <verified / partially unverified>; date YYYY-MM-DD`
4. `## Conclusion` → `## Environment` (module/hardware, SDK/firmware, customer) → `## Symptom / repro` → `## Key logs (excerpt)` (fenced `text`) → `## Tried / analysis` → `## TODO` → `## Links` (`[[related-note]]` only when real)

- Fenced code blocks must be paired (even count of \`\`\`). Table header must be followed by `| --- |` with no blank line. Wrap commands like `AT+XXX=<mode>` in backticks. Attachments: `![[file.ext]]`.

## 4. Write to disk

Do not paste large bodies into a PowerShell argv. Pick one path by host.

### 4.1 Linux (`wlt`)

```bash
mkdir -p /tmp/obsidian-save
cat > /tmp/obsidian-save/"<filename>.md" <<'EOF'
<full markdown>
EOF

# Push to Windows share; record the absolute Windows path from the success echo
# Typical: c:\users\ian.zhao\.wlt\shared\to_win\<filename>.md
# i.e. %USERPROFILE%\.wlt\shared\to_win\ — trust the echo, do not hardcode
"$WLT" put /tmp/obsidian-save/"<filename>.md" shared/to_win/"<filename>.md"

# Move into vault. Refuse if target exists — never overwrite.
# Example target: FCM962K; replace folder per §2.
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; $src="$env:USERPROFILE\.wlt\shared\to_win\<filename>.md"; $dst="D:\Ian.ZHAO\Documents\Quectel_MCU\20-模组\FCM962K\<filename>.md"; if(-not (Test-Path -LiteralPath $src)){ Write-Output "SHARED_NOT_FOUND"; exit 1 }; if(-not (Test-Path -LiteralPath (Split-Path -Parent $dst) -PathType Container)){ Write-Output "TARGET_DIR_MISSING"; exit 1 }; if(Test-Path -LiteralPath $dst){ Write-Output "TARGET_EXISTS"; exit 1 }; Move-Item -LiteralPath $src -Destination $dst -ErrorAction Stop; Test-Path -LiteralPath $dst'
```

- `shared/to_win` is a restricted share (`%USERPROFILE%\.wlt\shared\to_win\` on Windows). Do not `wlt put` straight to the D: vault (403).
- Attachments (`.png`/`.log`, …): same `wlt put` → move to `99-attachments/`; keep `![[...]]` in the body.

### 4.2 Windows (native)

```bash
# Prefer the write tool with a UTF-8 absolute D:\ path. PowerShell fallback:
PS '$dst="D:\Ian.ZHAO\Documents\Quectel_MCU\20-模组\FCM962K\<filename>.md"; $text=Get-Content -LiteralPath "<local-temp-file>" -Raw -Encoding UTF8; [IO.File]::WriteAllText($dst,$text,(New-Object Text.UTF8Encoding($false)))'
```

- No `wlt put` / `Move-Item` hop. Prefer DSH `write` / `edit` with `D:\...` when bash path quoting is awkward.

### 4.3 Verify (both)

`Test-Path` must be True; reread first 20 lines for frontmatter + title:

```bash
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; $p="D:\Ian.ZHAO\Documents\Quectel_MCU\<target-dir>\<filename>.md"; Test-Path -LiteralPath $p; Get-Content -LiteralPath $p -TotalCount 20 -Encoding UTF8'
```

## 5. Update index (default on)

After a successful write, append one row to the target folder's `* 索引.md` — touch nothing else:

1. Read the index first (do not invent format).
2. Append `| [[<basename-without-ext>]] | <one-line summary>≤40 chars |` from this conclusion.
3. Topic pages under `50-参考资料/主题索引/` — **suggest only**, list links in the final report.
4. Target `00-收件箱/` → skip all indexes; report suggested path + tags only.

Idempotent append via `PS` (Linux→wlt, Windows→native), no BOM:

```bash
PS '$p="D:\Ian.ZHAO\Documents\Quectel_MCU\<target-dir>\xx 索引.md"; $t=[IO.File]::ReadAllText($p,[Text.Encoding]::UTF8); if($t -notmatch "\[\[<basename>\]\]"){ $t=$t.TrimEnd()+"`n| [[<basename>]] | <summary> |`n"; [IO.File]::WriteAllText($p,$t,(New-Object Text.UTF8Encoding($false))) }; Write-Output "INDEX_OK"'
```

If the index is missing or the format does not match, stop — report only, do not force-write.

## 5b. Index close-loop

- After write: new note must have ≥1 inbound link (folder index row; add topic-page row when relevant).
- `🏠 仓库说明` §2 counts — **suggest only**: e.g. `37 篇 + 5 索引 + 1 导航（43 个文件）`. User confirms before any edit.
- Inbox archive: tags first, then index row. No zero-inbound notes (except empty drafts deleted with explicit user OK).

## 6. Final report

- New file: `D:\...\<filename>.md` + `[[<basename>]]`
- Routing rationale (keyword → folder)
- Tags used
- Index: updated `xx 索引.md (+1)` / topic-page suggestions
- Basename check: vault duplicates = 0, or suffix applied
- `仓库说明` §2 suggestion: `old → proposed` (not applied)
- Remind: Obsidian `Ctrl+R`; inbox notes review on Friday checklist

## 7. Red lines / failures

- Without explicit user ask: no delete, bulk move, mass overwrite, `robocopy /MIR`, or edits to archived bodies.
- Linux: `wlt run` is sync; use `--timeout <sec>` for long runs; jobs via `--request-id <ID> --no-wait` then `wlt job status/logs` (not legacy `wl`).
- Chinese/emoji names (e.g. `🏠 仓库说明.md`): always `-LiteralPath` + `-Encoding UTF8`; write with `UTF8Encoding($false)` (no BOM).
- Linux write then `Test-Path` False → read `wlt log`; do not blindly redo side-effect moves.
- Windows without `powershell.exe` → DSH `write` / `edit`, still respecting `-LiteralPath` / UTF-8 / no `.obsidian/`.
