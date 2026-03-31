# omnimem

> One knowledge base, every device, every AI editor.

跨设备、跨 AI 编辑器的个人知识库。无论你在哪台机器、用哪个 AI，`/mem` 始终连接同一套 Obsidian 笔记。

## 核心功能

| 指令 | 说明 | 示例 |
|------|------|------|
| `/mem <关键词>` | 语义搜索知识库 | `/mem 部署流程` |
| `/mem save [标题]` | 将对话要点保存为笔记 | `/mem save TCP探测迁移` |
| `/mem note [主题]` | 从当前项目代码提炼技术知识 | `/mem note 异步任务模式` |

## 工作原理

**搜索流程 `/mem <关键词>`**

```
用户输入 /mem 关键词
       │
       ▼
  SKILL.md 解析指令
       │
       ▼
  mcp__qmd__query          ← QMD MCP Server（本地进程）
  (lex + vec 双路召回)
       │
       ▼
  QMD 读取索引              ← 由 qmd update 建立的文件索引
  + 向量数据库              ← 由 qmd embed 生成的语义向量
       │
       ▼
  返回匹配笔记摘要
```

**写入流程 `/mem save` / `/mem note`**

```
用户输入 /mem save
       │
       ▼
  SKILL.md 提炼对话要点
       │
       ▼
  AI 写入 /tmp/mem_note.md  ← 临时文件（绕过 iCloud 直接操作）
       │
       ▼
  vault_io.py write          ← Python pathlib 写入 iCloud 目录
  （绕过 macOS TCC 沙箱，                IDE 子进程直接 mv/cat 会死锁）
       │
       ▼
  vault_io.py reindex
       ├── qmd update        ← 重建文件索引（让新笔记可被检索）
       └── qmd embed         ← 重新生成语义向量（让 vec 搜索命中新内容）
       │
       ▼
  Obsidian Vault（iCloud 同步到手机/iPad）
```

- **SKILL.md** — 定义 `/mem` 系列指令的调度逻辑、笔记模板、目录规则
- **vault_io.py** — 唯一的 Vault 写入入口，绕过 macOS TCC 沙箱限制
- **QMD** — 本地语义搜索引擎，词法（lex）+ 向量（vec）双路召回，通过 MCP 协议暴露给 AI

## 支持的编辑器

| 编辑器 | 状态 | Skill 路径 | MCP 配置 |
|--------|------|------------|---------|
| [Antigravity](https://antigravity.ai) | 支持 | `~/.gemini/skills/obsidian-mem/` | `~/.gemini/antigravity/mcp_config.json` |
| [Claude Code](https://claude.ai/code) | 支持 | `~/.claude/skills/mem/` | `~/.claude/settings.json` |
| [OpenClaw](https://openclaw.ai) | 支持 | `~/.openclaw/skills/mem/` | `~/.openclaw/openclaw.json` |

## 完整使用流程

> 从零安装到第一条知识笔记的完整走查。

### Step 1 — 安装依赖

```bash
# 安装 Bun（Node 替代品，用于运行 QMD）
curl -fsSL https://bun.sh/install | bash

# 安装 QMD（笔记语义搜索引擎）
bun install -g @tobilu/qmd
```

安装 [Obsidian](https://obsidian.md)（官网下载，无需命令行）。

### Step 2 — 克隆并运行安装脚本

```bash
git clone <this-repo> && cd ai-personal-assistant

# Claude Code 用户
bash install.sh --editor claude-code

# Antigravity 用户
bash install.sh --editor antigravity

# 自定义 Vault 路径（不想放 iCloud 时）
bash install.sh --editor claude-code --vault ~/Documents/MyVault
```

脚本自动完成：检查依赖 → 创建 Vault 目录结构 → 安装 Skill 和 vault_io.py → 写入 MCP 配置 → 建立 QMD 索引。

### Step 3 — 打开 Obsidian

1. 打开 Obsidian → **Open folder as vault**
2. 选择 `ObsidianVault`（或你指定的 `--vault` 路径）
3. 可以看到自动生成的 `Projects/`、`Learning/`、`Notes/` 三个目录

### Step 4 — 验证安装

```bash
# 写一条测试笔记
echo "# Test" > /tmp/t.md
python3 ~/.claude/skills/mem/scripts/vault_io.py write Notes/test.md /tmp/t.md

# 确认文件出现在 Vault
ls ~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault/Notes/

# 重建索引：内部依次执行 qmd update（文件索引）+ qmd embed（语义向量）
python3 ~/.claude/skills/mem/scripts/vault_io.py reindex
```

### Step 5 — 在 AI 编辑器中使用

重启编辑器后，在任意对话中：

```
# 搜索已有笔记
/mem 异步任务

# 把当前对话要点存成笔记
/mem save

# 从当前项目代码提炼知识
/mem note 缓存策略
```

### Step 6 — 日积月累

每次结束一个有价值的对话或攻克一个技术难题时，用 `/mem save` 或 `/mem note` 沉淀知识。QMD 的语义搜索会随着笔记增多越来越准——知识库的价值随时间复利增长。

---

## 快速安装

### 一键安装

```bash
git clone <this-repo> && cd ai-personal-assistant

# 安装 Antigravity 版本（默认）
bash install.sh

# 安装 Claude Code 版本
bash install.sh --editor claude-code

# 安装 OpenClaw 版本
bash install.sh --editor openclaw

# 同时安装所有版本
bash install.sh --editor all

# 自定义 Vault 路径（不用 iCloud 时）
bash install.sh --editor claude-code --vault ~/Documents/MyVault
```

脚本会自动：检查依赖 → 创建 Vault 目录 → 安装 Skill → 配置 MCP → 建立 QMD 索引

### 手动安装

如果你更喜欢手动操作，按以下步骤进行。

#### 1. 安装前置依赖

| 工具 | 用途 | 安装命令 |
|------|------|---------|
| [Obsidian](https://obsidian.md) | 知识库 UI | 官网下载 |
| [Bun](https://bun.sh) | QMD 运行时 | `curl -fsSL https://bun.sh/install \| bash` |
| [QMD](https://github.com/tobilu/qmd) | 笔记语义搜索 | `bun install -g @tobilu/qmd` |
| Python 3.11+ | vault_io 脚本 | macOS 自带或 `brew install python` |
| Node.js | MCP server | `brew install node` |

#### 2. 创建 Obsidian Vault（iCloud 同步）

```bash
VAULT=~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault
mkdir -p "$VAULT"/{Projects,Learning,Notes}
```

打开 Obsidian → **Open folder as vault** → 选择 `ObsidianVault`。

#### 3. 安装 obsidian-mem Skill

将 Skill 文件复制到 Antigravity 的 skills 目录：

```bash
SKILL_DIR=~/.gemini/skills/obsidian-mem
mkdir -p "$SKILL_DIR/scripts"

# 从本仓库复制（假设你已 clone 到当前目录）
cp skills/antigravity/SKILL.md  "$SKILL_DIR/SKILL.md"
cp skills/vault_io.py           "$SKILL_DIR/scripts/vault_io.py"
chmod +x "$SKILL_DIR/scripts/vault_io.py"
```

#### 4. 配置 MCP Server

编辑 `~/.gemini/antigravity/mcp_config.json`（参考 `config/antigravity/mcp_config.json`）：

```json
{
  "mcpServers": {
    "qmd": {
      "command": "<YOUR_HOME>/.bun/bin/qmd",
      "args": ["mcp"]
    }
  }
}
```

> 将 `<YOUR_HOME>` 替换为你的 home 目录绝对路径，如 `/Users/yourname`。

#### 5. 配置 rules.md（Antigravity）或 CLAUDE.md（Claude Code）

**Antigravity** — 编辑 `~/.gemini/antigravity/rules.md`，追加（内容见 `config/antigravity/rules.md`）：

```markdown
# 自定义指令

- `/mem <关键词>` — 搜索 Obsidian 知识库（触发 obsidian-mem skill）
- `/mem save [标题]` — 保存对话要点到 Obsidian（触发 obsidian-mem skill）
- `/mem note [主题]` — 从当前项目提炼技术知识（触发 obsidian-mem skill）
```

**Claude Code** — 编辑 `~/.claude/CLAUDE.md`，追加（内容见 `config/claude-code/CLAUDE.md`）：

```markdown
# 自定义指令

- `/mem <关键词>` — 搜索 Obsidian 知识库（触发 mem skill）
- `/mem save [标题]` — 保存对话要点到 Obsidian（触发 mem skill）
- `/mem note [主题]` — 从当前项目提炼技术知识（触发 mem skill）
```

#### 6. 建立 QMD 索引

```bash
qmd collection add knowledge ~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault "**/*.md"

# 建立文件索引
qmd update

# 生成语义向量（用于 /mem 语义搜索）
qmd embed
```

## 验证安装

```bash
# 1. 写入测试
echo "# Test Note" > /tmp/test_note.md
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py write Notes/test.md /tmp/test_note.md
# （Claude Code 用户替换为 ~/.claude/skills/mem/scripts/vault_io.py）

# 2. 确认文件已写入
cat ~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault/Notes/test.md

# 3. 索引测试
python3 ~/.gemini/skills/obsidian-mem/scripts/vault_io.py reindex

# 4. 清理测试文件
rm ~/Library/Mobile\ Documents/com~apple~CloudDocs/ObsidianVault/Notes/test.md
```

全部通过后，重启 Antigravity 编辑器，在对话中输入 `/mem` 即可使用。

## 仓库结构

```
ai-personal-assistant/
├── README.md                              ← 你正在看的这个文件
├── install.sh                             ← 一键安装脚本（支持 --editor 参数）
├── skills/
│   ├── vault_io.py                        ← iCloud 文件写入脚本（两个编辑器共用）
│   ├── antigravity/
│   │   └── SKILL.md                       ← Antigravity /mem 指令定义
│   └── claude-code/
│       └── SKILL.md                       ← Claude Code /mem 指令定义
└── config/
    ├── antigravity/
    │   ├── mcp_config.json                ← Antigravity MCP 配置模板
    │   └── rules.md                       ← Antigravity 全局规则参考模板
    └── claude-code/
        └── CLAUDE.md                      ← Claude Code 全局指令片段
```

**安装后的系统目录分布：**

```
# Antigravity
~/.gemini/
  antigravity/
    rules.md                               ← AI 行为规则（全局生效）
    mcp_config.json                        ← MCP Server 配置
  skills/
    obsidian-mem/
      SKILL.md
      scripts/vault_io.py

# Claude Code
~/.claude/
  CLAUDE.md                                ← 全局指令（含 /mem 说明）
  settings.json                            ← MCP Server 配置（含 qmd）
  skills/
    mem/
      SKILL.md
      scripts/vault_io.py

# 共享 Vault
~/Library/Mobile Documents/com~apple~CloudDocs/
  ObsidianVault/
    Projects/                              ← 项目技术文档（按项目名分子目录）
    Learning/                              ← 通用技术知识、学习笔记
    Notes/                                 ← 想法、决策记录、杂记
```

## 日常使用

```bash
# 搜索知识库
/mem 部署流程

# 保存当前对话要点（自动生成标题）
/mem save

# 保存并指定标题
/mem save TCP探测迁移方案

# 扫描当前项目，建议可沉淀的技术主题
/mem note

# 从代码提炼指定主题的知识笔记
/mem note 异步任务模式
```

## 笔记模板

### 对话保存模板（/mem save）

```markdown
---
date: 2024-01-15
source: antigravity
tags: [fastapi, deployment]
---

# 标题

## 背景
解决了什么问题

## 要点
- 关键结论和决策

## 代码片段
> 仅保留关键代码

## 参考
- 相关文件路径或链接
```

### 代码提炼模板（/mem note）

```markdown
---
date: 2024-01-15
source: project-name
tags: [async, python]
---

# 技术主题

## 模式概述
这个技术模式解决什么问题，适用场景

## 实现要点
- 核心实现逻辑
- 容易踩的坑和解决方案

## 代码示例
> 从项目中提取的最小化示例

## 适用边界
- 什么情况下用 / 不该用
```

## 已知限制与解决方案

| 限制 | 原因 | 解决方案 |
|------|------|---------|
| Antigravity 终端无法写入 iCloud 目录 | macOS TCC 沙箱对 IDE 子进程的限制 | `vault_io.py` 用 Python pathlib 绕过 |
| `qmd embed` 可能报错 | Bun SQLite 不支持某些扩展 | lex 搜索仍可正常使用 |
| 搜索结果依赖索引 | QMD 不会自动监听文件变更 | 写入后自动调用 `reindex`（内含 `qmd update` + `qmd embed`）；也可手动执行两步 |

## 卸载

```bash
# 1. 移除 Skill
rm -rf ~/.gemini/skills/obsidian-mem

# 2. 移除 MCP 配置中的 qmd 条目
# 编辑 ~/.gemini/antigravity/mcp_config.json，删除 qmd 部分（参考 config/antigravity/mcp_config.json）

# 3. 移除 rules.md 中的 /mem 指令段
# 编辑 ~/.gemini/antigravity/rules.md，删除相关行

# 4. （可选）移除 QMD
bun remove -g @tobilu/qmd
qmd collection remove knowledge

# 注意：Obsidian Vault 数据不会被删除，需手动处理
```

## FAQ

**Q: 两个编辑器可以同时用吗？**
A: 可以。Vault 和 QMD 索引是共享的，两边都能读写同一份 Obsidian 笔记。运行 `bash install.sh --editor all` 即可。

**Q: 我不用 Antigravity 也不用 Claude Code，能用其他 AI 编辑器吗？**
A: `vault_io.py` 和 QMD MCP 是通用的——任何支持 MCP 协议的 AI 编辑器（如 Cursor）都可以接入 QMD 做搜索，只需按各自方式配置 MCP server，将 SKILL.md 的内容放入对应的 system prompt / rules 文件即可。

**Q: 不用 iCloud 可以吗？**
A: 可以。把 `vault_io.py` 和 `SKILL.md` 里的 Vault 路径改成你想要的本地目录就行。如果不需要 iCloud 同步，也就不存在 TCC 限制问题，理论上可以直接用 shell 命令写入。

**Q: vault_io.py 为什么不直接用 shell 命令？**
A: macOS 的 TCC（Transparency, Consent, and Control）安全机制会对 IDE 子进程访问 iCloud 目录施加限制，导致 `mv`、`cat` 等命令死锁。Python 的 `pathlib` 走的是不同的系统调用路径，不受此限制。
