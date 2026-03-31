---
name: obsidian-mem
description: Manage personal knowledge in Obsidian vault — search notes via QMD MCP, save conversation insights as structured markdown, and maintain vault organization. Use this skill whenever the user types /mem, asks to search their notes, save something to their knowledge base, or mentions Obsidian. Also triggers on requests like "记一下", "保存笔记", "搜笔记", or any knowledge management intent.
---

# Obsidian Memory Skill

Personal knowledge base operations for an Obsidian vault.

## Vault Location

Configured at install time. Stored in `~/.config/obsidian-mem/config.json` (`vault_root` field).
Override at runtime with the `OBSIDIAN_VAULT` environment variable.
Default (if unconfigured): `~/Library/Mobile Documents/com~apple~CloudDocs/ObsidianVault/`

## Helper Script

All file write/move operations MUST use the Python helper script at:
`~/.gemini/skills/obsidian-mem/scripts/vault_io.py`

This is required because Antigravity's shell commands (mv, cat) deadlock on iCloud paths due to macOS TCC restrictions. Python's native file I/O bypasses this.

Commands:
```bash
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py write <vault-relative-path> <content-file>
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py move <source> <vault-relative-dest>
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py mkdir <vault-relative-path>
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py reindex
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

File names: descriptive English with hyphens, e.g. `overview.md`, `factor-mining-pipeline.md`.

## Dispatch on ARGUMENTS

| ARGUMENTS pattern | Operation |
|-------------------|-----------|
| starts with `save` | Save conversation → vault |
| starts with `note` | Extract code knowledge → vault |
| starts with `update` | Update existing note |
| starts with `list` | List vault contents |
| starts with `#` | Tag-based search |
| empty or anything else | Semantic search |

---

## Operations

### 1. Search — `/mem <query>`

Search the Obsidian vault using QMD MCP tools.

1. Use `mcp_qmd_query` with combined lex + vec sub-queries for best recall
2. Set `intent` parameter to disambiguate the search
3. Return matching note summaries and key content snippets
4. If results are poor, suggest narrower keywords

### 2. Save — `/mem save [title]`

Save conversation insights to the vault.

**Steps:**
1. Distill the current conversation into key decisions, conclusions, and patterns
2. Auto-generate a title if none provided
3. Determine the correct directory (Projects/Learning/Notes)
4. Write note content to a temp file (e.g. `/tmp/note.md`)
5. Use vault_io.py to write into the vault and reindex:

```bash
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py write <target-path> /tmp/note.md
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py reindex
```

**Note template:**

```markdown
---
date: YYYY-MM-DD
source: antigravity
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

### 3. Note — `/mem note [topic]`

从当前项目代码库中提炼精华，生成可复用的技术知识笔记。

与 `/mem save` 的区别：save 记录对话，note 研究代码。

**Steps:**
1. 根据 topic 研究当前项目的相关代码（grep、view_file 等）
2. 提炼出可复用的模式、架构决策、踩坑经验
3. 如果 topic 省略，主动扫描项目结构后建议几个值得沉淀的主题
4. 写入 `Notes/<topic>.md`
5. 使用 vault_io.py 写入并 reindex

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

### 4. Update — `/mem update <title-or-keywords>`

更新已有笔记，避免同一主题产生多份重复内容。

**Steps:**
1. 用 `mcp_qmd_query` 搜索匹配的已有笔记，找到最相关的一篇
2. 读取原文内容
3. 将当前对话的新 insights 与原文合并（补充要点，更新结论，不删除有效内容）
4. 写入临时文件后用 vault_io.py 覆盖写回原路径并 reindex：

```bash
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py write <original-path> /tmp/note.md
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py reindex
```

### 5. List — `/mem list`

```bash
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py list
```

输出 vault 中所有笔记，按目录分组展示。

### 6. Tag Search — `/mem #tag`

1. 从 ARGUMENTS 中提取所有 tag（如 `#fastapi #python` → `["fastapi", "python"]`）
2. 用 grep 在 vault 内搜索 frontmatter 中包含这些 tag 的笔记
3. 读取匹配笔记的标题和摘要并返回

### 7. Organize — vault restructuring

When asked to reorganize the vault:
1. Use `mcp_qmd_query` to understand current content
2. Propose the new structure to the user
3. Use vault_io.py `move` and `mkdir` commands to execute
4. Run `vault_io.py reindex` after completion
