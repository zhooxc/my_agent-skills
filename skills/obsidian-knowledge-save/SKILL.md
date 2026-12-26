---
name: obsidian-knowledge-save
description: 'Search, reuse, and save durable knowledge in the Obsidian vault D:\Ian.ZHAO\Documents\Quectel_MCU. Save: extract reusable knowledge from the conversation, classify type/status, route and name the note, write YAML metadata, update indexes, and verify the file. Retrieve: search existing notes, check applicability and verification status, resolve conflicts, and cite note paths. Supports Windows-native access and Linux-to-Windows (wlt) access. Use when the user asks to save, archive, record, or summarize knowledge into Obsidian, or to look up, reuse, or verify existing vault knowledge.'
---

# Obsidian Knowledge Save

## 1. Mission

Turn useful information from the current task or conversation into durable, reusable knowledge in the user's Obsidian vault.

The vault serves both humans and AI agents:

- Human-readable: concise Chinese titles, conclusion-first writing, clear sections, readable tables and code blocks.
- Agent-readable: consistent YAML metadata, explicit knowledge type and verification status, searchable keywords, applicability conditions, source traceability, and stable links.
- Low-maintenance: perform only the writes needed for this save operation; do not reorganize the vault or perform unrelated cleanup.

This skill covers both **saving** (§3–§16) and **retrieving** (`references/retrieval-guide.md`) vault knowledge. It is not a general vault maintenance tool.

### 1.1 Choose the workflow

- **Retrieve** when the user asks what the vault knows, wants prior experience or notes, or when historical evidence could change the answer. First read `references/retrieval-guide.md` and follow its read-only workflow. Do not write notes in retrieval mode.
- **Save** when the user asks to save, archive, record, or summarize knowledge. Follow §3–§16 of this file.
- If a task both retrieves and saves, complete the read-only retrieval first, cite what was found, then write only the new or updated note the user requested.

## 2. Vault and platform rules

Vault root:

`D:\Ian.ZHAO\Documents\Quectel_MCU`

Detect the host before any file operation. Do not infer the host from `DSH_HOME`, `USERPROFILE`, path style, or tool names.

### 2.1 Detect host

PowerShell / pwsh:

```powershell
$win = ($env:OS -eq 'Windows_NT') -or $IsWindows
```

Bash:

```bash
uname -s
# Linux -> Linux bridge
# MINGW*/MSYS*/CYGWIN*/NT* -> Windows host
```

On Windows, prefer native `pwsh` and native `D:\...` paths. Never call `wlt` on Windows.

On Linux, use the WinLinuxTunnel bridge (`wlt`). Do not assume the Windows vault is mounted locally.

### 2.2 Linux bridge preflight

```bash
WLT=~/wlt/linux/wlt   # or `wlt` if available on PATH
"$WLT" status
```

Require the bridge to report a healthy agent/control/user connection and synchronized rules. If unavailable or unhealthy, stop before writing and report the blocker. Do not silently save to a different local directory.

PowerShell adapter for Linux-hosted operations:

```bash
PS() {
  "$WLT" run --json --exe powershell -- -NoProfile -Command "$1" \
    | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("out",""), end=""); print(d.get("err",""), end="", file=sys.stderr)'
}
```

Check the vault:

```bash
PS '[Console]::OutputEncoding=[Text.Encoding]::UTF8; Test-Path -LiteralPath "D:\Ian.ZHAO\Documents\Quectel_MCU"'
```

Must return `True`.

### 2.3 Windows preflight

```powershell
[Console]::OutputEncoding=[Text.Encoding]::UTF8
Test-Path -LiteralPath 'D:\Ian.ZHAO\Documents\Quectel_MCU'
```

Must return `True`.

### 2.4 Hard filesystem rules

- Write Markdown (`.md`) notes only, except user-requested attachments explicitly handled under `99-attachments/`.
- Never modify `.obsidian/`.
- Never delete, rename, bulk-move, or overwrite archived notes.
- Never use destructive synchronization such as `robocopy /MIR`.
- Use UTF-8 without BOM.
- Use literal-path-safe PowerShell operations for Chinese names and paths.
- Check for filename collisions before writing.
- Verify the exact target file after writing.
- If a write or move has an uncertain result, inspect the destination before retrying. Never blindly repeat a side effect.
- Tell the user to refresh Obsidian with `Ctrl+R` only after a successful external write, if the new note does not appear automatically.

## 3. Decide what should be saved

Save information that has future reference or reuse value, including:

- Troubleshooting findings and verified fixes.
- Technical explanations, API/AT-command/protocol references.
- Code analysis, implementation decisions, design rationale.
- Build, flashing, debugging, Git and development-environment procedures.
- Customer/project requirements, issue records, decisions and progress.
- Experiments, measurements, test results and failed approaches.
- General learning notes, reusable workflows and useful daily knowledge.

Do not save merely to create volume. Do not save greetings, transient chat, unsupported speculation with no reusable context, or content that contains no durable information.

If the user explicitly asks to save something, comply unless blocked by safety or missing source access. If only part of the conversation is useful, save that part.

## 4. Source extraction and evidence discipline

### 4.1 Select the source scope

Do not summarize only the latest assistant message by default.

Use the **relevant conversation context for the current task**:

1. Identify the user's underlying question, task, or problem.
2. Include relevant user-provided facts, logs, code, test results, constraints, and decisions from earlier turns in the same task.
3. Include assistant analysis only when it is supported by evidence or clearly marked as inference.
4. Preserve corrections and later test results; newer evidence may supersede earlier hypotheses.
5. Exclude unrelated conversation topics.

If the user asks to save a specific answer only, limit the source to that answer.

If a referenced attachment, file, Jira issue, repository, or external page is essential but not available in the current context, do not invent its contents. Use the relevant available connector/tool to inspect it if permitted; otherwise mark the source detail as unavailable and save only supported information.

### 4.2 Separate evidence classes

Every important claim must be distinguishable as one of:

- **已验证（verified）**: supported by an explicit test, reproduced behavior, authoritative source, or user confirmation.
- **部分验证（partially_verified）**: verified only in some environments, boards, versions, or conditions.
- **推测（hypothesis）**: plausible interpretation that has not been confirmed.
- **待验证（todo）**: a proposed next step or missing evidence.
- **已否定（rejected）**: tested and found ineffective, false, or inapplicable under stated conditions.

Do not upgrade a hypothesis to a verified fact because it sounds technically plausible.

For a test result, preserve:
- What was tested.
- Exact relevant conditions.
- Expected result.
- Actual result.
- Scope of validation (one board, multiple boards, one firmware build, etc.).

For failed approaches, record the tested condition and observed outcome. Do not label an approach universally invalid if it failed only in one environment.

### 4.3 Preserve exact technical details

When present and relevant, capture:

- Product/module/chip/platform and hardware revision.
- SDK, firmware, branch, commit, toolchain and build configuration.
- Interface, pin, clock, bus width, voltage, IP/subnet and other numeric parameters.
- Reproduction steps and expected/actual behavior.
- Short, decisive log excerpts.
- Commands and code snippets that are necessary to reproduce or apply the result.
- Jira/ticket IDs, repository paths, document names and source links.

Do not normalize away meaningful distinctions such as `25MHz` vs `50MHz`, `1-bit` vs `4-bit`, branch names, error codes, GPIO identifiers, or signed/unsigned image markers.

Avoid copying huge logs. Keep the smallest excerpt that supports the conclusion and point to the original attachment or source when available.

### 4.4 Privacy and secrets

Never store passwords, access tokens, private keys, session cookies, personal account identifiers, or other secrets. Redact sensitive spans while preserving the technical meaning.

Do not copy private or sensitive information into filenames, tags, keywords, index rows, or metadata.

## 5. Knowledge type and lifecycle

Choose exactly one primary `type`:

| type | Use for |
|---|---|
| `troubleshooting` | A fault, symptom, investigation and diagnosis |
| `solution` | A reusable solution or implementation pattern |
| `technical_reference` | API, AT command, protocol, chip, SDK or mechanism reference |
| `procedure` | Repeatable operation or test procedure |
| `environment` | Toolchain, OS, build environment, installation or configuration |
| `code_analysis` | Code path, function behavior, architecture or source analysis |
| `project_record` | Customer/project requirement, status, decision or meeting record |
| `experiment` | Controlled test, comparison, measurement or exploratory attempt |
| `learning_note` | General learning material or concept explanation |
| `daily_note` | Durable daily record or task note |

Choose one primary `status`:

- `confirmed`: the key conclusion or procedure has been verified in the stated scope.
- `partially_verified`: some parts or conditions are verified; important uncertainty remains.
- `hypothesis`: the main explanation is not yet verified.
- `reference`: informational material with no claim of having been tested.
- `in_progress`: work is ongoing and no stable conclusion exists.
- `superseded`: newer evidence or a newer note replaces this one.
- `rejected`: the central approach or conclusion was tested and rejected.

Do not confuse `type` with `status`. A troubleshooting note can be `partially_verified`; a procedure can be `reference` if it is documented but not tested.

Use `confidence` only as a concise evidence-strength indicator:

- `high`: direct reproduction, authoritative source, or explicit user confirmation.
- `medium`: multiple consistent clues or partial testing.
- `low`: limited evidence or a tentative inference.

Status is mandatory; confidence is optional. Never let confidence override the explicit verification status.

## 6. Routing: preserve the existing vault structure

Use these existing folders and names exactly:

| Path | When |
|---|---|
| `00-收件箱/` | Classification genuinely unclear |
| `10-日常/` | Daily notes and durable todos |
| `20-模组/<module>/` | FCM360W · FCM362K · FCM962K · FCMH65D · FGM840R · RTL8721F |
| `30-客户项目/<customer>/` | 海尔 · 迪奇普 · 光鉴 · 鼎匠 · EDV · 芯云 · 图力换 · 宏天微 · 顾家 |
| `40-流程与工艺/Git/` | Git, Gerrit and version control |
| `40-流程与工艺/编译与环境/` | Build systems, toolchains and development environments |
| `40-流程与工艺/烧录与产测/` | Flashing, production test and manufacturing |
| `50-参考资料/主题索引/` | Cross-module topic indexes |
| `50-参考资料/芯片与手册/` | Chip, datasheet and vendor documentation |
| `50-参考资料/通用/` | General reusable technical references |
| `99-attachments/` | User-requested or source-required images/logs/files |

Existing navigation pages:
- `10-日常/日常 导航.md`
- `20-模组/模组 导航.md`
- `30-客户项目/客户项目 导航.md`

Routing order:

1. Jira/FAE ID: route by module/customer, not into a separate Jira folder. Include the ID in the filename and `jira` field.
2. Module-specific issue: `20-模组/<module>/`.
3. Module + customer: choose the more specific destination; add customer metadata/tag and cross-link the customer project when that project folder exists.
4. Pure Git/build/flash procedure: use the matching `40-流程与工艺/` subfolder.
5. Cross-module technical reference: `50-参考资料/`.
6. Customer-specific requirements or project records without a dominant module: `30-客户项目/<customer>/`.
7. Daily/todo: `10-日常/`.
8. Unclear: `00-收件箱/`, with `status: in_progress` or the best truthful status and an explicit classification TODO.

Do not create new top-level folders or rename existing folders unless the user explicitly asks.

## 7. Filename rules

- Use a concise, searchable Chinese problem/topic phrase.
- Include the module or platform when needed to distinguish similar topics.
- Jira filename is mandatory when a Jira ID is known: `<JIRA-id>（<Chinese brief>）.md`.
- Non-Jira examples: `AT指令（FCM962K）.md`, `连接32字符热点名称失败.md`, `R03分支SPI问题.md`.
- Daily note: `YYYY年MM月.md` (preserve the existing convention).
- Todo legacy convention: `To-Do List YYYY-MM-DD.md`.
- Avoid vague names such as `问题总结.md`, `技术记录.md`, or `新笔记.md`.
- Never invent a Jira ID. If none exists, use a normal filename; do not ask solely because Jira is absent.

Before writing, search for an exact basename across the vault. If a collision exists:
1. Inspect the existing note's title/type/topic if accessible.
2. If it is the same knowledge, follow §10 duplicate handling.
3. If it is different, add a distinguishing module, customer, platform or date suffix.
4. Never overwrite or rename the existing note.

## 8. Frontmatter schema

Use YAML frontmatter once, at the very beginning of the file. Do not repeat frontmatter in the body.

Recommended schema:

```yaml
---
id: "FAE-254544"
title: "FCM962K休眠唤醒后AT口无数据"
type: troubleshooting
status: partially_verified
created: 2026-12-25
updated: 2026-12-25
source_type: conversation
source_ref: "FAE-254544"
module: FCM962K
customer: null
platform: AIC8800M40
chip: AIC8800
sdk_version: null
firmware_branch: null
jira: "FAE-254544"
confidence: medium
tags:
  - 模组/FCM962K
  - 主题/休眠与低功耗
keywords:
  - GPIO唤醒
  - Hibernate
  - UART
  - AT口无数据
---
```

Rules:

- `id`: use Jira ID when available; otherwise use a stable unique identifier. If no reliable ID-generation mechanism exists, omit it rather than inventing a collision-prone value.
- `title`: same as the H1 title and filename stem.
- `type` and `status`: mandatory controlled values from §5.
- `created`: date first saved. `updated`: date of the latest meaningful update to this note.
- `source_type`: one of `conversation`, `jira`, `repository`, `document`, `web`, `test`, `manual`, as applicable.
- `source_ref`: concise source identifier or relative path; omit if unavailable.
- `module`, `customer`, `platform`, `chip`, `sdk_version`, `firmware_branch`, `jira`: include only when supported; use YAML `null` only when a schema consumer benefits from an explicit empty field. Otherwise omit unknown fields.
- `confidence`: optional `high`, `medium`, or `low`.
- `tags`: use existing vault tag conventions. Always add `模组/<module>` for a module note. Add `客户/<customer>` for a customer-specific note. Add up to three relevant `主题/` tags from existing vocabulary when applicable. Do not invent a new tag taxonomy casually.
- `keywords`: 3–10 concrete search terms, including product names, error strings, interface names, functions or concepts. Avoid generic filler such as `问题`, `技术`, `记录`.
- Keep YAML valid: quote strings containing YAML-sensitive punctuation; use lists for tags and keywords; do not put Markdown formatting in YAML.

## 9. Note body templates

Use the template matching the primary `type`. Keep the note concise and evidence-dense. Omit empty sections; never fill sections with invented or repetitive `未知/未提供` text.

Every note begins:

```markdown
# <title>

> Knowledge type: `<type>` | Status: `<status>` | Source: <source reference or source description> | Created: YYYY-MM-DD
```

### 9.1 troubleshooting

```markdown
## 结论

## 现象与影响

## 环境与适用范围

## 复现条件与步骤

## 证据与关键日志

## 原因分析
- 已验证：
- 推测：

## 解决方案
### 已验证方案
### 待验证方案

## 已尝试但无效的方案

## 适用条件与限制

## 后续事项

## 关联知识
```

### 9.2 solution

```markdown
## 解决什么问题

## 适用条件

## 操作步骤

## 关键配置或代码

## 验证结果

## 限制与回滚

## 关联知识
```

### 9.3 technical_reference / learning_note

```markdown
## 概述

## 核心机制

## 关键参数 / API / 概念

## 使用示例

## 注意事项与限制

## 来源与参考

## 关联知识
```

### 9.4 procedure

```markdown
## 目的与适用范围

## 前置条件

## 操作步骤

## 预期结果与判定标准

## 异常处理

## 安全注意事项

## 关联知识
```

### 9.5 environment

```markdown
## 环境概况

## 依赖与版本

## 安装 / 配置步骤

## 验证方法

## 常见问题

## 恢复 / 卸载

## 关联知识
```

### 9.6 code_analysis

```markdown
## 分析目标

## 代码位置与调用关系

## 执行流程

## 关键变量 / 状态 / 接口

## 结论

## 风险与边界条件

## 关联知识
```

### 9.7 project_record

```markdown
## 背景与目标

## 需求 / 问题

## 当前进展

## 已确认决策

## 待办与风险

## 相关工单 / 资料

## 关联知识
```

### 9.8 experiment

```markdown
## 实验目的

## 实验条件

## 变量与方法

## 结果记录

## 分析与结论

## 可复现性与限制

## 下一步实验
```

### 9.9 daily_note

```markdown
## 重要记录

## 已完成

## 待办

## 决策与经验

## 关联知识
```

Body rules:

- Put the actionable conclusion near the top.
- Use Chinese prose; retain exact English identifiers, APIs, commands, error strings and code.
- Distinguish facts, inferences and TODOs explicitly.
- Keep logs short and preserve exact decisive lines in fenced `text` blocks.
- Use fenced code blocks with matching fences.
- Escape or inline-code command syntax containing angle brackets, e.g. `AT+XXX=<mode>`.
- Use Obsidian links only when the target note is confirmed to exist.
- Link to source files/attachments only when they were actually saved and their paths are known.
- Do not create empty headings just to satisfy a template.

## 10. Duplicate detection and knowledge evolution

Filename uniqueness is not enough. Before creating a note:

1. Check exact basename in the vault.
2. Check the target folder's index for related titles.
3. Search likely matching terms in the relevant folder or index when tools permit.
4. Compare problem identity: symptom, module/platform, interface, error signature, root cause and applicable version.

Choose one action:

- **Exact duplicate**: do not create another note. Report the existing path and why it matches.
- **Same topic, new evidence**: do not silently rewrite history. If the existing note is clearly the canonical record and appending an update is safe, append a dated `## 更新记录` entry only after reading the full relevant note and confirming no overwrite of existing content. Otherwise create a separate supplement note and link both.
- **Related but distinct problem**: create a new note and add a real cross-link.
- **Conflicting conclusions**: preserve both evidence sets; record the conflict and conditions. Do not choose a winner without evidence.
- **Old information superseded**: mark as superseded only when the old note can be safely and explicitly updated; otherwise create a new note that references it and explain the newer evidence.

Default safety: create-only. Any edit to an existing note body requires clear justification and must be append-only unless the user explicitly authorizes broader editing.

## 11. Index and navigation updates

Indexes are retrieval aids, not decorative catalogs.

### 11.1 Target folder index

After a successful note write:

1. Locate the target folder's existing `* 索引.md`.
2. Read it before editing; preserve its exact format.
3. Append one concise row with a real Obsidian link and a useful summary (preferably <= 60 Chinese characters).
4. Do not add a duplicate row.
5. If the index is missing or its format is unclear, do not invent one. Report the missing index and the suggested row.

Typical row:

```markdown
| [[FAE-254544（FCM962K休眠唤醒后AT口无数据）]] | GPIO唤醒后AT口无数据；仅部分板卡验证 | partially_verified |
```

If the existing index uses only two columns, preserve that schema; do not force the third status column.

### 11.2 Topic index

For cross-module knowledge, identify up to two relevant topic-index pages under `50-参考资料/主题索引/`.

- Update only if the relevant page exists and its format is clear.
- Otherwise report a suggested topic link; do not create or rewrite topic pages automatically.

### 11.3 Navigation pages and vault overview

Do not update navigation pages for every note. Update them only when the user explicitly authorizes a new folder/index structure or a folder is created under an approved workflow.

Do not edit `AGENTS.md` counts automatically. Report a proposed count change only if the count can be reliably determined.

### 11.4 No orphan notes

A successfully saved note should have at least one inbound discovery path:
- target folder index row, or
- an existing navigation/index entry that already covers the folder.

If the index cannot be safely updated, report that the note was saved but its index entry remains pending. Do not claim the ingestion is fully complete.

## 12. Write workflow

### 12.1 Prepare before writing

1. Detect host and complete preflight.
2. Determine knowledge type, status, destination and filename.
3. Extract evidence and draft the note.
4. Validate YAML, title, links, code fences and technical values.
5. Check filename collision and related-note duplication.
6. Read the target index and confirm it can be safely updated.
7. Ensure destination directory exists. Do not create unapproved top-level folders.

### 12.2 Linux: write through wlt

Create a UTF-8 temporary file:

```bash
mkdir -p /tmp/obsidian-save
cat > /tmp/obsidian-save/"<filename>.md" <<'EOF'
<complete markdown note>
EOF
```

Push to the restricted Windows share:

```bash
"$WLT" put /tmp/obsidian-save/"<filename>.md" shared/to_win/"<filename>.md"
```

Do not push directly to the D: vault; the restricted share is the supported route.

Move from the share into the target vault folder. Refuse if the destination exists:

```powershell
$src = "$env:USERPROFILE\.wlt\shared\to_win\<filename>.md"
$dst = "D:\Ian.ZHAO\Documents\Quectel_MCU\<target-folder>\<filename>.md"

if (-not (Test-Path -LiteralPath $src)) { throw "SHARED_NOT_FOUND" }
if (-not (Test-Path -LiteralPath (Split-Path -Parent $dst) -PathType Container)) { throw "TARGET_DIR_MISSING" }
if (Test-Path -LiteralPath $dst) { throw "TARGET_EXISTS" }

Move-Item -LiteralPath $src -Destination $dst -ErrorAction Stop
Test-Path -LiteralPath $dst
```

Use the actual share path reported by `wlt put` if it differs from the typical path. Do not assume or hardcode a different path.

### 12.3 Windows: native write

Prefer the available native file write tool with the absolute D: path. If using PowerShell, write from a UTF-8 temporary file:

```powershell
$dst = 'D:\Ian.ZHAO\Documents\Quectel_MCU\<target-folder>\<filename>.md'
if (Test-Path -LiteralPath $dst) { throw 'TARGET_EXISTS' }

$content = Get-Content -LiteralPath '<local-temp-file>' -Raw -Encoding UTF8
[IO.File]::WriteAllText($dst, $content, [Text.UTF8Encoding]::new($false))
```

Do not pass a large Markdown body directly as a command-line argument.

### 12.4 Index write

Use the same host-specific path:
- Linux: `PS` adapter through `wlt`.
- Windows: native `pwsh`.

Read the index first. Append only the new row, preserving UTF-8 without BOM. Before appending, re-check that the link is not already present. If the index changed unexpectedly, stop and report instead of overwriting concurrent edits.

## 13. Verification

After writing:

1. Confirm the exact target file exists.
2. Read back the file (at least frontmatter and title; preferably the complete note for a high-value note).
3. Confirm UTF-8 Chinese text is intact.
4. Confirm YAML delimiters and required fields.
5. Confirm code fences are paired.
6. Confirm the target index contains exactly one link row, if updated.
7. Confirm no existing note was overwritten.
8. If any verification fails, report the precise failure. Do not claim success.

For Linux-to-Windows writes, if `Test-Path` returns false:
- Inspect `wlt` logs and share state.
- Determine whether the move already occurred.
- Do not repeat `wlt put` or `Move-Item` blindly.

## 14. Final report

Keep the report concise and factual:

- Result: saved / duplicate found / blocked / partially saved.
- File: absolute path and `[[Obsidian link]]`.
- Type and status.
- Destination rationale.
- Key tags and keywords.
- Index: updated / pending / not applicable.
- Duplicate check: exact duplicate / related note / no match found (state the search scope).
- Verification: file and index checks.
- Any unresolved evidence or follow-up TODO.
- Remind `Ctrl+R` only when appropriate.

Never report a write, index update, verification, or duplicate search that was not actually performed.

## 15. Failure handling

- Bridge unavailable: stop; do not write elsewhere.
- Vault unavailable: stop; report the failed precondition.
- Destination folder missing: do not silently create a new taxonomy; report the missing folder.
- Filename collision: inspect and disambiguate; never overwrite.
- Index missing/ambiguous: save only if the note destination is valid, then report index pending; do not invent an index.
- Duplicate detected: do not create another copy.
- Uncertain write result: inspect before retry.
- Missing Jira ID: continue with a non-Jira filename.
- Missing environment details: omit them or mark the specific point as unknown only when that uncertainty matters.
- Source unavailable: save only supported facts and clearly identify unavailable evidence.

## 16. Final quality checklist

Before declaring success, verify:

- [ ] Relevant task context was considered, not merely the last assistant reply.
- [ ] Facts, hypotheses, failed attempts and TODOs are distinguishable.
- [ ] Exactly one primary knowledge type and one valid status are assigned.
- [ ] Frontmatter is valid and contains no invented values.
- [ ] Filename is concise, Chinese and collision-safe.
- [ ] Existing vault folders and naming conventions are preserved.
- [ ] Note is readable by a human and retrievable by an Agent.
- [ ] Applicable conditions and limitations are recorded when relevant.
- [ ] Duplicate search scope is honestly reported.
- [ ] File write and read-back verification succeeded.
- [ ] Index is updated or explicitly reported as pending.
- [ ] No unrelated file or `.obsidian/` content was changed.
