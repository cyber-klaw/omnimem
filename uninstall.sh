#!/usr/bin/env bash
#
# mem — 卸载脚本
#
# 用法:
#   bash uninstall.sh                        # 卸载所有编辑器
#   bash uninstall.sh --editor claude-code   # 仅卸载指定编辑器
#
set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }

EDITOR="all"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --editor) EDITOR="$2"; shift 2 ;;
        *) echo "未知参数: $1"; exit 1 ;;
    esac
done

echo ""
echo "=== mem 卸载脚本 ==="
echo "    编辑器: $EDITOR"
echo ""
read -p "确认卸载？(y/N) " -n 1 -r
echo
[[ $REPLY =~ ^[Yy]$ ]] || exit 0

# ── 移除 JSON 中的 qmd MCP 条目 ─────────────────────────────────

remove_qmd_from_json() {
    local file="$1"
    local key_path="$2"   # "mcpServers" or "mcp.servers"
    [ -f "$file" ] || return
    python3 - "$file" "$key_path" <<'PYEOF'
import sys, json, pathlib
p = pathlib.Path(sys.argv[1])
key_path = sys.argv[2]
data = json.loads(p.read_text())
if key_path == "mcpServers":
    data.get("mcpServers", {}).pop("qmd", None)
elif key_path == "mcp.servers":
    data.get("mcp", {}).get("servers", {}).pop("qmd", None)
p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
PYEOF
}

# ── Antigravity ──────────────────────────────────────────────────

if [[ "$EDITOR" == "antigravity" || "$EDITOR" == "all" ]]; then
    echo "=== [Antigravity] 卸载 ==="

    rm -rf "$HOME/.gemini/skills/obsidian-mem"
    info "已移除 ~/.gemini/skills/obsidian-mem"

    local_rules="$HOME/.gemini/antigravity/rules.md"
    if [ -f "$local_rules" ] && grep -q "/mem" "$local_rules"; then
        warn "请手动从 $local_rules 中移除 /mem 相关行"
    fi

    local_mcp="$HOME/.gemini/antigravity/mcp_config.json"
    if [ -f "$local_mcp" ]; then
        remove_qmd_from_json "$local_mcp" "mcpServers"
        info "已从 mcp_config.json 移除 qmd 条目"
    fi
fi

# ── Claude Code ──────────────────────────────────────────────────

if [[ "$EDITOR" == "claude-code" || "$EDITOR" == "all" ]]; then
    echo "=== [Claude Code] 卸载 ==="

    rm -rf "$HOME/.claude/skills/mem"
    info "已移除 ~/.claude/skills/mem"

    local_claude_md="$HOME/.claude/CLAUDE.md"
    if [ -f "$local_claude_md" ] && grep -q "/mem" "$local_claude_md"; then
        warn "请手动从 $local_claude_md 中移除 /mem 相关行"
    fi

    local_settings="$HOME/.claude/settings.json"
    if [ -f "$local_settings" ]; then
        remove_qmd_from_json "$local_settings" "mcpServers"
        info "已从 settings.json 移除 qmd 条目"
    fi
fi

# ── OpenClaw ─────────────────────────────────────────────────────

if [[ "$EDITOR" == "openclaw" || "$EDITOR" == "all" ]]; then
    echo "=== [OpenClaw] 卸载 ==="

    rm -rf "$HOME/.openclaw/skills/mem"
    info "已移除 ~/.openclaw/skills/mem"

    local_oc="$HOME/.openclaw/openclaw.json"
    if [ -f "$local_oc" ]; then
        remove_qmd_from_json "$local_oc" "mcp.servers"
        info "已从 openclaw.json 移除 qmd 条目"
    fi
fi

# ── 共享配置 ─────────────────────────────────────────────────────

if [[ "$EDITOR" == "all" ]]; then
    rm -rf "$HOME/.config/obsidian-mem"
    info "已移除 ~/.config/obsidian-mem"

    echo ""
    read -p "是否同时移除 QMD knowledge 索引？(y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        qmd collection remove knowledge 2>/dev/null && info "QMD 索引已移除" || warn "QMD 索引移除失败（可能已不存在）"
    fi
fi

echo ""
echo -e "${GREEN}=== 卸载完成 ===${NC}"
echo "注意：Obsidian Vault 数据未被删除，请手动处理。"
