#!/usr/bin/env python3
"""
Obsidian vault file manager.
Handles write/move/mkdir/list/reindex operations to iCloud Obsidian vault,
bypassing macOS TCC restrictions that block IDE subprocesses.

Usage:
  python vault_io.py write <target_path> <content_file>
  python vault_io.py move <source> <destination>
  python vault_io.py mkdir <directory_path>
  python vault_io.py list
  python vault_io.py reindex
"""

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

_CONFIG_FILE = Path.home() / ".config/obsidian-mem/config.json"
_DEFAULT_VAULT = Path.home() / "Library/Mobile Documents/com~apple~CloudDocs/ObsidianVault"


def _load_vault_root() -> Path:
    # 1. Config file written by install.sh
    if _CONFIG_FILE.exists():
        data = json.loads(_CONFIG_FILE.read_text())
        if "vault_root" in data:
            return Path(data["vault_root"])
    # 2. Environment variable override
    env = os.environ.get("OBSIDIAN_VAULT")
    if env:
        return Path(env)
    # 3. Default (iCloud)
    return _DEFAULT_VAULT


VAULT_ROOT = _load_vault_root()
QMD_BIN = Path.home() / ".bun/bin/qmd"


def resolve(p: str) -> Path:
    """Resolve a path to an absolute vault path if not already absolute."""
    path = Path(p)
    return path if path.is_absolute() else VAULT_ROOT / path


def _ensure_icloud_downloaded(path: Path, timeout: float = 30.0):
    """If an iCloud placeholder exists for path, trigger download and wait."""
    placeholder = path.parent / f".{path.name}.icloud"
    if not placeholder.exists():
        return
    subprocess.run(["brctl", "download", str(path)], capture_output=True)
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if path.exists():
            return
        time.sleep(0.5)
    raise TimeoutError(f"iCloud file not downloaded after {timeout}s: {path}")


def cmd_write(target_path: str, content_file: str):
    """Write content from a local file to the vault."""
    target = resolve(target_path)
    target.parent.mkdir(parents=True, exist_ok=True)
    _ensure_icloud_downloaded(target)
    target.write_text(Path(content_file).read_text(encoding="utf-8"), encoding="utf-8")
    print(f"Written: {target}")


def cmd_move(source: str, destination: str):
    """Move a file or directory within or into the vault."""
    src = Path(source)
    _ensure_icloud_downloaded(src)
    dst = resolve(destination)
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(src, dst)
    print(f"Moved: {source} -> {dst}")


def cmd_mkdir(directory_path: str):
    """Create directory in the vault."""
    target = resolve(directory_path)
    target.mkdir(parents=True, exist_ok=True)
    print(f"Created: {target}")


def cmd_list():
    """List all notes in the vault grouped by directory."""
    notes = sorted(VAULT_ROOT.rglob("*.md"))
    if not notes:
        print("Vault is empty.")
        return
    current_dir = None
    for note in notes:
        rel = note.relative_to(VAULT_ROOT)
        d = str(rel.parent)
        if d != current_dir:
            current_dir = d
            print(f"\n{d}/")
        print(f"  {rel.name}")
    print(f"\n{len(notes)} notes total")


def cmd_reindex():
    """Trigger QMD re-indexing (sync) and embedding update (background)."""
    if not QMD_BIN.exists():
        print(f"QMD not found at {QMD_BIN}", file=sys.stderr)
        sys.exit(1)
    # update runs synchronously — search depends on a fresh index
    result = subprocess.run([str(QMD_BIN), "update"], capture_output=True, text=True)
    print(result.stdout)
    if result.stderr:
        print(result.stderr, file=sys.stderr)
    # embed runs in background — don't block the AI conversation
    subprocess.Popen(
        [str(QMD_BIN), "embed"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    print("Embedding updating in background...")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)

    cmd = sys.argv[1]

    if cmd == "write" and len(sys.argv) == 4:
        cmd_write(sys.argv[2], sys.argv[3])
    elif cmd == "move" and len(sys.argv) == 4:
        cmd_move(sys.argv[2], sys.argv[3])
    elif cmd == "mkdir" and len(sys.argv) == 3:
        cmd_mkdir(sys.argv[2])
    elif cmd == "list":
        cmd_list()
    elif cmd == "reindex":
        cmd_reindex()
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
