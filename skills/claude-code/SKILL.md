---
name: mem
description: Personal Obsidian knowledge base operations. Use this skill when the user types /mem, /mem save, /mem note, asks to search their notes, save something to their knowledge base, or mentions Obsidian. Also triggers on Chinese requests like "记一下", "保存笔记", "搜笔记", "沉淀一下", or any knowledge management intent.
argument-hint: [关键词 | save [标题] | note [主题]]
allowed-tools: [Bash, Read, Glob, Grep, Write]
---

# Obsidian Memory Skill

Personal knowledge base operations for an Obsidian vault.

## Vault Location

Configured at install time. Stored in `~/.config/obsidian-mem/config.json` (`vault_root` field).
Override at runtime with the `OBSIDIAN_VAULT` environment variable.
Default (if unconfigured): `~/Library/Mobile Documents/com~apple~CloudDocs/ObsidianVault/`

## Helper Script

All file write/move operations MUST use the Python helper script at:
`~/.claude/skills/mem/scripts/vault_io.py`

This is required because shell commands (mv, cat, echo >) deadlock on iCloud paths due to macOS TCC restrictions. Python's native file I/O bypasses this.

Commands:
```bash
python3 ~/.claude/skills/mem/scripts/vault_io.py write <vault-relative-path> <content-file>
python3 ~/.claude/skills/mem/scripts/vault_io.py move <source> <vault-relative-dest>
python3 ~/.claude/skills/mem/scripts/vault_io.py mkdir <vault-relative-path>
python3 ~/.claude/skills/mem/scripts/vault_io.py reindex
```

## Directory Structure

```
ObsidianVault/
  Projects/<project-name>/    ← 项目技术文档
  Learning/<topic>/            ← 通用技术知识、学习笔记
  Notes/                       ← 想法、决策记录、杂记
```

Determine the target directory by content:
- Tied to a specific codebase → `Projects/<project-name>/`
- General technical knowledge → `Learning/<topic>/`
- Ideas, decisions, misc → `Notes/`

File names: descriptive English with hyphens, e.g. `overview.md`, `async-task-patterns.md`.

## Dispatch on ARGUMENTS

Parse `$ARGUMENTS` to determine operation:

| ARGUMENTS pattern | Operation |
|-------------------|-----------|
| starts with `save` | Save conversation → vault |
| starts with `note` | Extract code knowledge → vault |
| starts with `update` | Update existing note |
| starts with `list` | List vault contents |
| starts with `#` | Tag-based search |
| empty or anything else | Semantic search |

---

## Operation 1: Search — `/mem <query>`

When ARGUMENTS is a keyword or empty.

1. Use `mcp__qmd__query` tool with combined lex + vec sub-queries for best recall
2. Set `intent` parameter to disambiguate the search
3. Return matching note summaries and key content snippets
4. If results are poor, suggest narrower keywords

---

## Operation 2: Save — `/mem save [title]`

When ARGUMENTS starts with `save`. Title is the remainder (may be empty).

Save insights from the current conversation to the vault.

**Steps:**
1. Distill the conversation into key decisions, conclusions, and patterns worth keeping
2. Auto-generate a title if none provided
3. Determine the correct directory (Projects/Learning/Notes)
4. Write note content to `/tmp/mem_note.md`
5. Use vault_io.py to write into the vault and reindex:

```bash
python3 ~/.claude/skills/mem/scripts/vault_io.py write <target-path> /tmp/mem_note.md
python3 ~/.claude/skills/mem/scripts/vault_io.py reindex
```

**Note template:**

```markdown
---
date: YYYY-MM-DD
source: claude-code
tags: [tag1, tag2]
---

# <Title>

## 背景
<1-2 sentences on what problem this conversation addressed>

## 要点
- <Only record information that changes understanding>

## 代码片段
> Omit if no code is relevant. Only keep key snippets.

## 参考
- <Related file paths or external links>
```

---

## Operation 3: Note — `/mem note [topic]`

When ARGUMENTS starts with `note`. Topic is the remainder (may be empty).

从当前项目代码库中提炼精华，生成可复用的技术知识笔记。

与 `/mem save` 的区别：save 记录对话，note 研究代码。

**Steps:**
1. 根据 topic 研究当前项目的相关代码（Grep、Read、Glob 等）
2. 提炼出可复用的模式、架构决策、踩坑经验
3. 如果 topic 省略，扫描项目结构后建议几个值得沉淀的主题，等用户确认再执行
4. 写入 `/tmp/mem_note.md`，然后用 vault_io.py 存入 `Notes/<topic>.md`
5. 执行 reindex

**Note 模板:**

```markdown
---
date: YYYY-MM-DD
source: <project-name>
tags: [tag1, tag2]
---

# <Topic>

## 模式概述
<这个技术模式解决什么问题，适用场景>

## 实现要点
- <核心实现逻辑，不贴完整代码，只说关键思路>
- <容易踩的坑和解决方案>

## 代码示例
> 从项目中提取的最小化示例

## 适用边界
- <什么情况下用，什么情况下不该用>
```

---

## Operation 4: Update — `/mem update <title-or-keywords>`

When ARGUMENTS starts with `update`. Remainder is the note title or search keywords.

更新已有笔记，避免同一主题产生多份重复内容。

**Steps:**
1. 用 `mcp__qmd__query` 搜索匹配的已有笔记，找到最相关的一篇
2. 用 Read 工具读取原文内容
3. 将当前对话的新insights与原文合并（补充要点，更新结论，不删除有效内容）
4. 写入 `/tmp/mem_note.md`
5. 用 vault_io.py 覆盖写回原路径并 reindex：

```bash
python3 ~/.claude/skills/mem/scripts/vault_io.py write <original-path> /tmp/mem_note.md
python3 ~/.claude/skills/mem/scripts/vault_io.py reindex
```

---

## Operation 5: List — `/mem list`

When ARGUMENTS starts with `list`.

```bash
python3 ~/.claude/skills/mem/scripts/vault_io.py list
```

输出 vault 中所有笔记，按目录分组展示。

---

## Operation 6: Tag Search — `/mem #tag`

When ARGUMENTS starts with `#`.

1. 从 ARGUMENTS 中提取所有 tag（如 `#fastapi #python` → `["fastapi", "python"]`）
2. 用 Grep 在 vault 内搜索 frontmatter 中包含这些 tag 的笔记：

```bash
grep -rl "tag" ~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault
```

3. 读取匹配笔记的标题和摘要并返回
