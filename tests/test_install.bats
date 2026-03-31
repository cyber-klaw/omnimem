#!/usr/bin/env bats
#
# Tests for install.sh
# Strategy: run install.sh as a subprocess with a fake $HOME and mocked
# external commands (bun, qmd, claude) injected via PATH.
#

INSTALL="$BATS_TEST_DIRNAME/../install.sh"
REPO="$BATS_TEST_DIRNAME/.."

# ── helpers ──────────────────────────────────────────────────────

setup() {
    FAKE_HOME="$(mktemp -d)"

    # Mock bin dir — prepended to PATH so these shadow real commands
    mkdir -p "$FAKE_HOME/bin"

    # bun: succeeds silently
    printf '#!/bin/bash\nexit 0\n' > "$FAKE_HOME/bin/bun"
    chmod +x "$FAKE_HOME/bin/bun"

    # qmd: succeeds silently (collection add / update / mcp)
    printf '#!/bin/bash\nexit 0\n' > "$FAKE_HOME/bin/qmd"
    chmod +x "$FAKE_HOME/bin/qmd"

    # claude: present
    printf '#!/bin/bash\nexit 0\n' > "$FAKE_HOME/bin/claude"
    chmod +x "$FAKE_HOME/bin/claude"

    export MOCK_PATH="$FAKE_HOME/bin:$PATH"
}

teardown() {
    rm -rf "$FAKE_HOME"
}

# Run install.sh with fake HOME and mocked PATH.
# Usage: run_install [args...]
run_install() {
    HOME="$FAKE_HOME" PATH="$MOCK_PATH" bash "$INSTALL" "$@"
}

# ── argument parsing ──────────────────────────────────────────────

@test "invalid --editor value exits with error" {
    run run_install --editor cursor
    [ "$status" -ne 0 ]
    [[ "$output" == *"无效的 --editor 值"* ]]
}

@test "unknown flag exits with error" {
    run run_install --unknown-flag
    [ "$status" -ne 0 ]
}

# ── antigravity install ───────────────────────────────────────────

@test "antigravity: installs SKILL.md to correct path" {
    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.gemini/skills/obsidian-mem/SKILL.md" ]
}

@test "antigravity: installs vault_io.py to correct path" {
    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.gemini/skills/obsidian-mem/scripts/vault_io.py" ]
}

@test "antigravity: writes mcp_config.json with resolved qmd path" {
    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    local mcp="$FAKE_HOME/.gemini/antigravity/mcp_config.json"
    [ -f "$mcp" ]
    # Should NOT contain the placeholder
    run grep "__QMD_BIN__" "$mcp"
    [ "$status" -ne 0 ]
}

@test "antigravity: skips mcp_config.json if already exists" {
    mkdir -p "$FAKE_HOME/.gemini/antigravity"
    echo '{"existing":true}' > "$FAKE_HOME/.gemini/antigravity/mcp_config.json"

    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    # Content should be unchanged
    run grep '"existing"' "$FAKE_HOME/.gemini/antigravity/mcp_config.json"
    [ "$status" -eq 0 ]
}

@test "antigravity: writes rules.md" {
    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.gemini/antigravity/rules.md" ]
}

@test "antigravity: skips rules.md if /mem already present" {
    mkdir -p "$FAKE_HOME/.gemini/antigravity"
    echo '/mem already here' > "$FAKE_HOME/.gemini/antigravity/rules.md"

    run run_install --editor antigravity
    [ "$status" -eq 0 ]
    # File should still contain the original content unchanged
    run grep "already here" "$FAKE_HOME/.gemini/antigravity/rules.md"
    [ "$status" -eq 0 ]
}

# ── claude-code install ───────────────────────────────────────────

@test "claude-code: installs SKILL.md to correct path" {
    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.claude/skills/mem/SKILL.md" ]
}

@test "claude-code: installs vault_io.py to correct path" {
    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.claude/skills/mem/scripts/vault_io.py" ]
}

@test "claude-code: creates settings.json with qmd entry" {
    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    local settings="$FAKE_HOME/.claude/settings.json"
    [ -f "$settings" ]
    run grep '"qmd"' "$settings"
    [ "$status" -eq 0 ]
}

@test "claude-code: merges into existing settings.json without overwriting" {
    mkdir -p "$FAKE_HOME/.claude"
    echo '{"existing_key":"existing_value"}' > "$FAKE_HOME/.claude/settings.json"

    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    # Both old and new keys should be present
    run grep '"existing_key"' "$FAKE_HOME/.claude/settings.json"
    [ "$status" -eq 0 ]
    run grep '"qmd"' "$FAKE_HOME/.claude/settings.json"
    [ "$status" -eq 0 ]
}

@test "claude-code: skips settings.json if qmd already configured" {
    mkdir -p "$FAKE_HOME/.claude"
    echo '{"mcpServers":{"qmd":{"command":"/old/qmd","args":["mcp"]}}}' \
        > "$FAKE_HOME/.claude/settings.json"

    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    # Old qmd path should be preserved
    run grep '"/old/qmd"' "$FAKE_HOME/.claude/settings.json"
    [ "$status" -eq 0 ]
}

@test "claude-code: appends /mem to CLAUDE.md" {
    mkdir -p "$FAKE_HOME/.claude"
    echo "# Existing content" > "$FAKE_HOME/.claude/CLAUDE.md"

    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    run grep "/mem" "$FAKE_HOME/.claude/CLAUDE.md"
    [ "$status" -eq 0 ]
}

@test "claude-code: skips CLAUDE.md append if /mem already present" {
    mkdir -p "$FAKE_HOME/.claude"
    printf '# Config\n/mem already configured\n' > "$FAKE_HOME/.claude/CLAUDE.md"
    local before
    before="$(wc -l < "$FAKE_HOME/.claude/CLAUDE.md")"

    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    local after
    after="$(wc -l < "$FAKE_HOME/.claude/CLAUDE.md")"
    [ "$after" -eq "$before" ]
}

# ── vault config ─────────────────────────────────────────────────

@test "default vault path written to config.json" {
    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    local cfg="$FAKE_HOME/.config/obsidian-mem/config.json"
    [ -f "$cfg" ]
    run grep "ObsidianVault" "$cfg"
    [ "$status" -eq 0 ]
}

@test "--vault flag writes custom path to config.json" {
    run run_install --editor claude-code --vault "$FAKE_HOME/MyVault"
    [ "$status" -eq 0 ]
    run grep "MyVault" "$FAKE_HOME/.config/obsidian-mem/config.json"
    [ "$status" -eq 0 ]
}

@test "--vault creates vault subdirectories" {
    local custom_vault="$FAKE_HOME/CustomVault"
    run run_install --editor claude-code --vault "$custom_vault"
    [ "$status" -eq 0 ]
    [ -d "$custom_vault/Projects" ]
    [ -d "$custom_vault/Learning" ]
    [ -d "$custom_vault/Notes" ]
}

# ── openclaw install ─────────────────────────────────────────────

@test "openclaw: installs SKILL.md to correct path" {
    run run_install --editor openclaw
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.openclaw/skills/mem/SKILL.md" ]
}

@test "openclaw: installs vault_io.py to correct path" {
    run run_install --editor openclaw
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.openclaw/skills/mem/scripts/vault_io.py" ]
}

@test "openclaw: creates openclaw.json with qmd entry" {
    run run_install --editor openclaw
    [ "$status" -eq 0 ]
    local cfg="$FAKE_HOME/.openclaw/openclaw.json"
    [ -f "$cfg" ]
    run grep '"qmd"' "$cfg"
    [ "$status" -eq 0 ]
}

@test "openclaw: merges into existing openclaw.json without overwriting" {
    mkdir -p "$FAKE_HOME/.openclaw"
    echo '{"existing_key":"existing_value"}' > "$FAKE_HOME/.openclaw/openclaw.json"

    run run_install --editor openclaw
    [ "$status" -eq 0 ]
    run grep '"existing_key"' "$FAKE_HOME/.openclaw/openclaw.json"
    [ "$status" -eq 0 ]
    run grep '"qmd"' "$FAKE_HOME/.openclaw/openclaw.json"
    [ "$status" -eq 0 ]
}

@test "openclaw: skips openclaw.json if qmd already configured" {
    mkdir -p "$FAKE_HOME/.openclaw"
    echo '{"mcp":{"servers":{"qmd":{"command":"/old/qmd","args":["mcp"]}}}}' \
        > "$FAKE_HOME/.openclaw/openclaw.json"

    run run_install --editor openclaw
    [ "$status" -eq 0 ]
    run grep '"/old/qmd"' "$FAKE_HOME/.openclaw/openclaw.json"
    [ "$status" -eq 0 ]
}

# ── --update mode ────────────────────────────────────────────────

@test "--update refreshes SKILL.md without changing settings.json" {
    # First do a full install so skill dir exists
    run run_install --editor claude-code
    [ "$status" -eq 0 ]
    local settings="$FAKE_HOME/.claude/settings.json"
    local original_settings
    original_settings="$(cat "$settings")"

    # Overwrite SKILL.md with stale content
    echo "# stale" > "$FAKE_HOME/.claude/skills/mem/SKILL.md"

    # Now update
    run run_install --editor claude-code --update
    [ "$status" -eq 0 ]

    # SKILL.md should be refreshed (no longer "stale")
    run grep "stale" "$FAKE_HOME/.claude/skills/mem/SKILL.md"
    [ "$status" -ne 0 ]

    # settings.json should be unchanged
    [ "$(cat "$settings")" = "$original_settings" ]
}

@test "--update skips missing skill dir" {
    run run_install --editor claude-code --update
    [ "$status" -eq 0 ]
    [[ "$output" == *"跳过"* ]]
}

# ── editor all ───────────────────────────────────────────────────

@test "--editor all installs all editors" {
    run run_install --editor all
    [ "$status" -eq 0 ]
    [ -f "$FAKE_HOME/.gemini/skills/obsidian-mem/SKILL.md" ]
    [ -f "$FAKE_HOME/.claude/skills/mem/SKILL.md" ]
    [ -f "$FAKE_HOME/.openclaw/skills/mem/SKILL.md" ]
}
