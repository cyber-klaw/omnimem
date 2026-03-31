#!/usr/bin/env bash
#
# Antigravity / Claude Code + Obsidian 个人知识管理系统 — 一键安装脚本
#
# 用法:
#   bash install.sh                                    # 安装 Antigravity 版本（默认）
#   bash install.sh --editor claude-code               # 安装 Claude Code 版本
#   bash install.sh --editor all                       # 同时安装两个版本
#   bash install.sh --vault ~/Documents/MyVault        # 使用自定义 Vault 路径
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; }

# ── 解析参数 ────────────────────────────────────────────────────

EDITOR="antigravity"
VAULT_OVERRIDE=""
UPDATE=0
QMD_BIN="$HOME/.bun/bin/qmd"   # defined early — used in install_qmd_if_needed below

while [[ $# -gt 0 ]]; do
    case "$1" in
        --editor) EDITOR="$2"; shift 2 ;;
        --vault)  VAULT_OVERRIDE="$2"; shift 2 ;;
        --update) UPDATE=1; shift ;;
        *) echo "未知参数: $1"; exit 1 ;;
    esac
done

if [[ "$EDITOR" != "antigravity" && "$EDITOR" != "claude-code" && "$EDITOR" != "openclaw" && "$EDITOR" != "all" ]]; then
    error "无效的 --editor 值: $EDITOR（可选: antigravity, claude-code, openclaw, all）"
    exit 1
fi

echo ""
echo "=== Obsidian 个人知识管理系统 安装脚本 ==="
echo "    编辑器: $EDITOR"
echo "    Vault:  ${VAULT_OVERRIDE:-（默认 iCloud）}"
echo "    模式:   $([ "$UPDATE" -eq 1 ] && echo '升级 Skill 文件' || echo '全新安装')"

# ── 升级模式：只更新 Skill 文件，不改动任何配置 ─────────────────

update_skill_files() {
    local skill_src="$1"
    local skill_dir="$2"
    if [ ! -d "$skill_dir" ]; then
        warn "未找到已安装的 Skill: $skill_dir（跳过）"
        return
    fi
    cp "$SCRIPT_DIR/$skill_src" "$skill_dir/SKILL.md"
    cp "$SCRIPT_DIR/skills/vault_io.py" "$skill_dir/scripts/vault_io.py"
    chmod +x "$skill_dir/scripts/vault_io.py"
    info "Skill 已更新: $skill_dir"
}

if [ "$UPDATE" -eq 1 ]; then
    echo ""
    echo "=== 升级 Skill 文件 ==="
    [[ "$EDITOR" == "antigravity" || "$EDITOR" == "all" ]] && \
        update_skill_files "skills/antigravity/SKILL.md" "$HOME/.gemini/skills/obsidian-mem"
    [[ "$EDITOR" == "claude-code" || "$EDITOR" == "all" ]] && \
        update_skill_files "skills/claude-code/SKILL.md" "$HOME/.claude/skills/mem"
    [[ "$EDITOR" == "openclaw" || "$EDITOR" == "all" ]] && \
        update_skill_files "skills/openclaw/SKILL.md" "$HOME/.openclaw/skills/mem"
    echo ""
    info "升级完成，MCP 配置和 Vault 设置保持不变"
    exit 0
fi

# ── 1. 检查前置依赖 ──────────────────────────────────────────────

echo ""
echo "=== 检查前置依赖 ==="

check_cmd() {
    if command -v "$1" &>/dev/null; then
        info "$1 已安装 ($(command -v "$1"))"
        return 0
    else
        error "$1 未安装"
        return 1
    fi
}

install_qmd_if_needed() {
    local required="$1"  # "required" or "optional"
    if command -v qmd &>/dev/null || [ -f "$QMD_BIN" ]; then
        info "qmd 已安装"
    elif command -v bun &>/dev/null; then
        warn "qmd 未安装，正在安装..."
        if bun install -g @tobilu/qmd; then
            info "qmd 安装完成"
        elif [[ "$required" == "required" ]]; then
            error "qmd 安装失败，请手动运行: bun install -g @tobilu/qmd"
            return 1
        else
            warn "qmd 安装失败，语义搜索不可用，请手动: bun install -g @tobilu/qmd"
        fi
    else
        warn "bun 未安装，跳过 qmd。语义搜索不可用（词法搜索仍可用）"
    fi
}

MISSING=0
check_cmd python3 || MISSING=1

if [[ "$EDITOR" == "antigravity" || "$EDITOR" == "all" ]]; then
    check_cmd bun || MISSING=1
    install_qmd_if_needed "required" || MISSING=1
fi

if [[ "$EDITOR" == "claude-code" || "$EDITOR" == "all" ]]; then
    if command -v claude &>/dev/null; then
        info "claude 已安装 ($(command -v claude))"
    else
        warn "claude CLI 未安装（可选，仅影响 MCP 配置写入）"
    fi
    [[ "$EDITOR" == "all" ]] || install_qmd_if_needed "optional"
fi

if [[ "$EDITOR" == "openclaw" || "$EDITOR" == "all" ]]; then
    [[ "$EDITOR" == "all" ]] || install_qmd_if_needed "optional"
fi

if [ "$MISSING" -eq 1 ]; then
    echo ""
    warn "部分依赖缺失，请先安装后重试。参考 README.md 的前置依赖章节。"
    echo "  Bun:  curl -fsSL https://bun.sh/install | bash"
    echo ""
    read -p "是否继续安装？(y/N) " -n 1 -r
    echo
    [[ $REPLY =~ ^[Yy]$ ]] || exit 1
fi

# ── 2. 创建 Obsidian Vault 目录 ──────────────────────────────────

echo ""
echo "=== 创建 Obsidian Vault ==="

VAULT_ROOT="${VAULT_OVERRIDE:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/ObsidianVault}"

for dir in Projects Learning Notes; do
    mkdir -p "$VAULT_ROOT/$dir"
done
info "Vault 目录已就绪: $VAULT_ROOT"

# 写入配置文件，供 vault_io.py 读取
CONFIG_FILE="$HOME/.config/obsidian-mem/config.json"
mkdir -p "$(dirname "$CONFIG_FILE")"
python3 - "$CONFIG_FILE" "$VAULT_ROOT" <<'PYEOF'
import sys, json, pathlib
p = pathlib.Path(sys.argv[1])
data = json.loads(p.read_text()) if p.exists() else {}
data["vault_root"] = sys.argv[2]
p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
PYEOF
info "配置已写入: $CONFIG_FILE"

# ── 共享工具函数 ─────────────────────────────────────────────────

install_skill() {
    local skill_src="$1"   # e.g. skills/antigravity/SKILL.md
    local skill_dir="$2"   # e.g. ~/.gemini/skills/obsidian-mem
    mkdir -p "$skill_dir/scripts"
    cp "$SCRIPT_DIR/$skill_src" "$skill_dir/SKILL.md"
    cp "$SCRIPT_DIR/skills/vault_io.py" "$skill_dir/scripts/vault_io.py"
    chmod +x "$skill_dir/scripts/vault_io.py"
    info "Skill 已安装到 $skill_dir"
}

setup_qmd_index() {
    echo ""
    echo "=== 配置 QMD 索引 ==="
    if [ -f "$QMD_BIN" ]; then
        "$QMD_BIN" collection add knowledge "$VAULT_ROOT" '**/*.md' 2>/dev/null && info "QMD collection 已添加" || warn "QMD collection 可能已存在，跳过"
        "$QMD_BIN" update 2>/dev/null && info "QMD 索引已更新" || warn "QMD 索引更新失败（vault 为空时属正常）"
    else
        warn "QMD 未找到，跳过。请安装后手动运行:"
        echo "  qmd collection add knowledge \"$VAULT_ROOT\" '**/*.md'"
        echo "  qmd update"
    fi
}

verify_install() {
    local skill_dir="$1" config_file="$2" config_label="$3" editor_name="$4"
    local ok=1
    [ -f "$skill_dir/SKILL.md" ]            && info "SKILL.md 存在"      || { error "SKILL.md 缺失"; ok=0; }
    [ -f "$skill_dir/scripts/vault_io.py" ] && info "vault_io.py 存在"   || { error "vault_io.py 缺失"; ok=0; }
    [ -f "$config_file" ]                   && info "$config_label 存在" || { error "$config_label 缺失"; ok=0; }
    [ "$ok" -eq 1 ] && info "$editor_name 安装完成" || error "$editor_name 安装有问题，请检查上方错误"
}

# ── 3a. 安装 Antigravity Skill ───────────────────────────────────

install_antigravity() {
    echo ""
    echo "=== [Antigravity] 安装 obsidian-mem Skill ==="

    local skill_dir="$HOME/.gemini/skills/obsidian-mem"
    install_skill "skills/antigravity/SKILL.md" "$skill_dir"

    echo ""
    echo "=== [Antigravity] 配置 MCP Server ==="

    local mcp_dir="$HOME/.gemini/antigravity"
    local mcp_file="$mcp_dir/mcp_config.json"
    mkdir -p "$mcp_dir"

    local qmd_path
    if command -v qmd &>/dev/null; then
        qmd_path="$(command -v qmd)"
    elif [ -f "$QMD_BIN" ]; then
        qmd_path="$QMD_BIN"
    else
        qmd_path="$QMD_BIN"
        warn "qmd 未找到，将写入默认路径 $qmd_path，安装 qmd 后生效"
    fi

    if [ -f "$mcp_file" ]; then
        warn "MCP 配置已存在: $mcp_file"
        warn "跳过覆盖。如需更新，请手动合并 config/antigravity/mcp_config.json"
    else
        python3 - "$SCRIPT_DIR/config/antigravity/mcp_config.json" "$mcp_file" "$qmd_path" <<'PYEOF'
import sys, json, pathlib
template, dest, qmd_path = sys.argv[1], sys.argv[2], sys.argv[3]
data = json.loads(pathlib.Path(template).read_text())
data["mcpServers"]["qmd"]["command"] = qmd_path
pathlib.Path(dest).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
PYEOF
        info "MCP 配置已写入: $mcp_file"
    fi

    echo ""
    echo "=== [Antigravity] 配置 rules.md ==="

    local rules_file="$mcp_dir/rules.md"
    if [ -f "$rules_file" ]; then
        if grep -q "/mem" "$rules_file"; then
            info "rules.md 已包含 /mem 指令，跳过"
        else
            warn "rules.md 已存在但未包含 /mem 指令，请手动追加:"
            echo '    # 自定义指令'
            echo '    - `/mem <关键词>` — 搜索 Obsidian 知识库'
            echo '    - `/mem save [标题]` — 保存对话要点'
            echo '    - `/mem note [主题]` — 提炼项目技术知识'
        fi
    else
        cp "$SCRIPT_DIR/config/antigravity/rules.md" "$rules_file"
        info "rules.md 已写入: $rules_file"
    fi

    echo ""
    echo "=== [Antigravity] 验证 ==="
    verify_install "$skill_dir" "$mcp_file" "mcp_config.json" "Antigravity"
}

# ── 3b. 安装 Claude Code Skill ───────────────────────────────────

install_claude_code() {
    echo ""
    echo "=== [Claude Code] 安装 mem Skill ==="

    local skill_dir="$HOME/.claude/skills/mem"
    install_skill "skills/claude-code/SKILL.md" "$skill_dir"

    echo ""
    echo "=== [Claude Code] 配置 MCP Server (settings.json) ==="

    local settings_file="$HOME/.claude/settings.json"

    local qmd_path
    if command -v qmd &>/dev/null; then
        qmd_path="$(command -v qmd)"
    elif [ -f "$QMD_BIN" ]; then
        qmd_path="$QMD_BIN"
    else
        qmd_path="$QMD_BIN"
        warn "qmd 未找到，将写入默认路径 $qmd_path，安装 qmd 后生效"
    fi

    python3 - "$settings_file" "$qmd_path" <<'PYEOF'
import sys, json, pathlib
path, qmd_path = sys.argv[1], sys.argv[2]
p = pathlib.Path(path)
data = json.loads(p.read_text()) if p.exists() else {}
if "qmd" in data.get("mcpServers", {}):
    print("settings.json 中已有 qmd MCP 配置，跳过")
    sys.exit(0)
data.setdefault("mcpServers", {})["qmd"] = {
    "type": "stdio",
    "command": qmd_path,
    "args": ["mcp"]
}
p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
PYEOF
    info "settings.json 已配置: $settings_file"

    echo ""
    echo "=== [Claude Code] 配置 CLAUDE.md 全局指令 ==="

    local claude_md="$HOME/.claude/CLAUDE.md"
    if [ -f "$claude_md" ] && grep -q "/mem" "$claude_md"; then
        info "~/.claude/CLAUDE.md 已包含 /mem 指令，跳过"
    else
        echo "" >> "$claude_md"
        cat "$SCRIPT_DIR/config/claude-code/CLAUDE.md" >> "$claude_md"
        info "CLAUDE.md 已追加 /mem 指令"
    fi

    echo ""
    echo "=== [Claude Code] 验证 ==="
    verify_install "$skill_dir" "$settings_file" "settings.json" "Claude Code"
}

# ── 3c. 安装 OpenClaw Skill ──────────────────────────────────────

install_openclaw() {
    echo ""
    echo "=== [OpenClaw] 安装 mem Skill ==="

    local skill_dir="$HOME/.openclaw/skills/mem"
    install_skill "skills/openclaw/SKILL.md" "$skill_dir"

    echo ""
    echo "=== [OpenClaw] 配置 MCP Server (openclaw.json) ==="

    local config_file="$HOME/.openclaw/openclaw.json"

    local qmd_path
    if command -v qmd &>/dev/null; then
        qmd_path="$(command -v qmd)"
    elif [ -f "$QMD_BIN" ]; then
        qmd_path="$QMD_BIN"
    else
        qmd_path="$QMD_BIN"
        warn "qmd 未找到，将写入默认路径 $qmd_path，安装 qmd 后生效"
    fi

    python3 - "$config_file" "$qmd_path" <<'PYEOF'
import sys, json, pathlib
path, qmd_path = sys.argv[1], sys.argv[2]
p = pathlib.Path(path)
data = json.loads(p.read_text()) if p.exists() else {}
if "qmd" in data.get("mcp", {}).get("servers", {}):
    print("openclaw.json 中已有 qmd MCP 配置，跳过")
    sys.exit(0)
data.setdefault("mcp", {}).setdefault("servers", {})["qmd"] = {
    "command": qmd_path,
    "args": ["mcp"]
}
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
PYEOF
    info "openclaw.json 已配置: $config_file"

    echo ""
    echo "=== [OpenClaw] 验证 ==="
    verify_install "$skill_dir" "$config_file" "openclaw.json" "OpenClaw"
}

# ── 4. 执行安装 ──────────────────────────────────────────────────

case "$EDITOR" in
    antigravity) install_antigravity ;;
    claude-code)  install_claude_code ;;
    openclaw)     install_openclaw ;;
    all)          install_antigravity; install_claude_code; install_openclaw ;;
esac

setup_qmd_index

# ── 5. 完成提示 ──────────────────────────────────────────────────

echo ""
echo -e "${GREEN}=== 安装完成! ===${NC}"
echo ""
echo "下一步:"
echo "  1. 打开 Obsidian → Open folder as vault → 选择 ObsidianVault"

if [[ "$EDITOR" == "antigravity" || "$EDITOR" == "all" ]]; then
    echo "  2. [Antigravity] 重启编辑器后输入 /mem 测试"
fi
if [[ "$EDITOR" == "claude-code" || "$EDITOR" == "all" ]]; then
    echo "  2. [Claude Code] 重启 Claude Code 后输入 /mem 测试"
fi
if [[ "$EDITOR" == "openclaw" || "$EDITOR" == "all" ]]; then
    echo "  2. [OpenClaw] 重启 OpenClaw 后输入 /mem 测试"
fi
echo ""
