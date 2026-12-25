---
name: obsidian-knowledge-retrieve
description: "Search and use the user's Obsidian Quectel_MCU knowledge vault as a local, evidence-aware knowledge base. Retrieve relevant notes, evaluate applicability and verification status, resolve conflicts cautiously, and cite note paths in answers."
---

# Agent Knowledge Retrieval Guide

## 1. Purpose

Use the Obsidian vault as a source of prior, reusable knowledge while solving current tasks.

The vault is designed for both human readers and AI agents. Retrieval must be accurate, scoped, evidence-aware and explainable.

Vault root:

`D:\Ian.ZHAO\Documents\Quectel_MCU`

This guide defines how to **find and use** knowledge. It does not authorize bulk edits, cleanup, deletion, or automatic changes to notes.

## 2. Core rules

1. Search before repeating substantial investigation when relevant historical knowledge may exist.
2. Do not assume a note is applicable just because its title or keywords look similar.
3. Read the note's `type`, `status`, module/platform/version, applicability, limitations and evidence before reusing a conclusion.
4. Never present `hypothesis`, `in_progress`, or `partially_verified` content as a confirmed universal fix.
5. Prefer evidence that matches the current hardware, SDK, firmware branch, configuration and reproduction conditions.
6. Preserve conflicting evidence. Explain the conflict rather than silently selecting one result.
7. Cite the exact note path or Obsidian link when using vault knowledge.
8. Distinguish vault-derived facts from current-session evidence, external sources and your own inference.
9. If no relevant knowledge is found, say what was searched and continue with independent analysis.
10. Do not modify the vault during retrieval unless the user separately asks to save or update knowledge.

## 3. Platform access

### Windows

Use native file/search tools and the vault path directly. Prefer literal-path-safe operations and UTF-8.

### Linux

The vault is on Windows. Use WinLinuxTunnel (`wlt`) only when the bridge is healthy:

```bash
WLT=~/wlt/linux/wlt   # or `wlt`
"$WLT" status
```

Require healthy agent/control/user connectivity and synchronized rules. Use the PowerShell adapter documented in the `obsidian-knowledge-save` skill to search/read Windows-side files.

Do not assume the vault is mounted locally. Do not silently search an unrelated directory if the bridge is unavailable.

## 4. Retrieval workflow

### Step 1: Parse the current task

Extract search facets from the user's current task:

- Main problem, goal or concept.
- Product/module/customer/project.
- Chip/platform/OS.
- SDK/firmware version, branch or commit.
- Interface/peripheral/protocol.
- Function/API/AT command/error code/log signature.
- Knowledge type needed: troubleshooting, solution, reference, procedure, environment, code analysis, project record, experiment or learning note.

Do not invent missing facets. Use the facets that are actually known.

### Step 2: Search the highest-value entry points

Search in this order, adapting to available search tools:

1. `AGENTS.md` for vault structure and any repository-specific guidance.
2. The relevant domain index:
   - `20-模组/<module>/*索引.md`
   - `30-客户项目/<customer>/*索引.md`
   - `40-流程与工艺/*索引.md`
   - `50-参考资料/主题索引/*`
3. Search the likely target folder for exact terms, aliases, function names, error strings and key parameters.
4. Search the whole vault only when the focused search is insufficient or the topic crosses domains.
5. Read the most relevant candidate notes in full before using them.

If the vault has no global search utility, use available file search tools or targeted directory/index scans. Do not claim semantic search if only filename or literal-text search was performed.

### Step 3: Rank candidate notes

Assess each candidate using these dimensions:

| Dimension | Questions |
|---|---|
| Problem match | Same symptom, error signature or goal? |
| Product match | Same module, chip, board or customer project? |
| Environment match | Same SDK, firmware, branch, OS and toolchain? |
| Configuration match | Same interface, clock, bus width, GPIO, mode and parameters? |
| Evidence strength | Directly tested, partly tested, documented, or inferred? |
| Freshness | Is there newer evidence or a superseding note? |
| Scope | Was it tested on one board or multiple boards? |

A title match alone is weak evidence. A note with matching conditions and direct test evidence is stronger.

### Step 4: Read before reuse

For every note that materially affects the answer, inspect:

- YAML `type` and `status`.
- `module`, `customer`, `platform`, `chip`, `sdk_version`, `firmware_branch`, `jira`.
- Conclusion and reproduction conditions.
- Verified results versus hypotheses.
- Applicability and limitations.
- Failed approaches and their exact test conditions.
- Related notes and source references.
- Any update history or superseding note.

Do not rely solely on an index summary when recommending an action.

### Step 5: Apply knowledge safely

Use the following policy:

| Note status | Permitted use |
|---|---|
| `confirmed` | Reuse within matching applicability conditions; still verify current environment |
| `partially_verified` | Use as a scoped lead; state what was and was not verified |
| `hypothesis` | Treat as a candidate explanation, not a fact |
| `reference` | Use as documentation; distinguish it from tested behavior |
| `in_progress` | Use only as work-in-progress context |
| `superseded` | Prefer the newer linked note; retain historical context if useful |
| `rejected` | Use as a warning only within the conditions where it failed |

When the current environment differs from the note:
- Explicitly state the mismatch.
- Do not directly transplant hardware-specific values or commands.
- Identify what must be revalidated.
- Prefer a safe diagnostic step over an unverified configuration change.

### Step 6: Resolve conflicts

When notes disagree:

1. Compare exact hardware, SDK, branch, configuration and test scope.
2. Compare direct test evidence against inference or documentation.
3. Check timestamps and explicit supersession links.
4. Determine whether the apparent conflict is explained by different conditions.
5. If unresolved, present both results and the missing experiment needed to decide.

Do not use note recency alone as proof that a conclusion is correct.

### Step 7: Answer with provenance

When vault knowledge contributes to an answer, cite it in a concise source section or inline:

```markdown
**知识库参考**
- `20-模组/FCM962K/FAE-xxxxx（问题摘要）.md` — 同类现象，部分板卡验证通过。
- `50-参考资料/主题索引/休眠与低功耗.md` — 相关机制与其他案例。
```

State whether each reference is:
- directly applicable,
- related but requires revalidation,
- a hypothesis,
- or a known failed approach.

Do not fabricate note paths or links. Only cite files actually found and read.

## 5. Domain-specific retrieval hints

### Embedded troubleshooting

Search using combinations of:
- module + symptom,
- chip + interface,
- error code/log fragment,
- function/API name,
- GPIO/pin/clock/bus width,
- SDK/branch/version.

Always compare board revision and test scope. A pass on one board does not establish a universal fix.

### AT commands and APIs

Search the exact command/function name first. Check:
- supported module/firmware,
- parameter ranges and defaults,
- command sequence and state prerequisites,
- response format and error codes,
- whether behavior is documented or experimentally verified.

### Build and development environments

Match OS, toolchain version, SDK branch, build system, environment variables and working directory. Do not apply a fix from a different toolchain or SDK without checking differences.

### Git and Gerrit

Search exact error text, command, branch and remote. Check repository and branch context before recommending destructive or history-rewriting commands. Never assume two repositories share the same remote or branch policy.

### Customer/project records

Search Jira/FAE ID first, then customer and module. Distinguish customer requirements, reported symptoms, internal reproduction and confirmed root cause. A customer report is not automatically a verified engineering conclusion.

### Procedures

Check prerequisites, target hardware, firmware version, expected output and safety constraints. Do not omit steps that determine whether the procedure is valid.

### Experiments

Compare controlled variables and preserve actual measurements. Do not generalize a result beyond its tested sample size or conditions.

### General learning/reference

Prefer authoritative documentation references when available. Keep version-sensitive claims scoped to the version recorded in the note.

## 6. Retrieval response pattern

For technical work, use this compact structure when relevant:

```markdown
### 知识库检索结果

- 找到：<N> 篇相关笔记
- 最相关：<note path>
- 适用性：直接适用 / 部分适用 / 仅供参考
- 验证状态：confirmed / partially_verified / hypothesis / ...

### 可复用经验

<What the note supports, with conditions>

### 当前任务需要重新确认

<Environment mismatches, missing evidence, or tests still needed>
```

Do not force this section into simple questions where the vault adds no value.

## 7. No-result and low-confidence behavior

If no useful note is found:

- State that no matching note was found in the searched scope.
- State whether the search covered an index, a folder or the full vault.
- Continue with independent analysis where possible.
- Do not invent historical precedent.

If only weakly related notes are found:
- Label them as related references.
- Explain the mismatch.
- Do not recommend their solution as directly applicable.

## 8. Feedback loop

When the current task produces new verified knowledge:

- Offer or use the separate `obsidian-knowledge-save` workflow when the user asks to save it.
- Preserve links between the new note and the historical note.
- Record whether the new result confirms, narrows, contradicts or supersedes the earlier knowledge.
- Do not silently rewrite the old conclusion.

## 9. Retrieval quality checklist

Before relying on a note:

- [ ] The note was actually found and read.
- [ ] Its type and status were checked.
- [ ] Its environment and applicability match the current task, or the mismatch is explicit.
- [ ] Verified facts are separated from hypotheses.
- [ ] Failed approaches are interpreted only within their tested conditions.
- [ ] Conflicts and newer evidence were checked where relevant.
- [ ] The answer cites the actual note path.
- [ ] No unsupported claim is attributed to the vault.
