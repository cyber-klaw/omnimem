"""Tests for skills/vault_io.py"""

import json
import subprocess
import sys
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest

sys.path.insert(0, str(Path(__file__).parent.parent / "skills"))
import vault_io


# ── _load_vault_root ────────────────────────────────────────────


def test_load_vault_root_from_config(tmp_path, monkeypatch):
    config = tmp_path / "config.json"
    config.write_text(json.dumps({"vault_root": str(tmp_path / "MyVault")}))
    monkeypatch.setattr(vault_io, "_CONFIG_FILE", config)
    monkeypatch.delenv("OBSIDIAN_VAULT", raising=False)
    assert vault_io._load_vault_root() == tmp_path / "MyVault"


def test_load_vault_root_from_env(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "_CONFIG_FILE", tmp_path / "nonexistent.json")
    monkeypatch.setenv("OBSIDIAN_VAULT", str(tmp_path / "EnvVault"))
    assert vault_io._load_vault_root() == tmp_path / "EnvVault"


def test_load_vault_root_default(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "_CONFIG_FILE", tmp_path / "nonexistent.json")
    monkeypatch.delenv("OBSIDIAN_VAULT", raising=False)
    assert vault_io._load_vault_root() == vault_io._DEFAULT_VAULT


def test_load_vault_root_config_takes_priority_over_env(tmp_path, monkeypatch):
    config = tmp_path / "config.json"
    config.write_text(json.dumps({"vault_root": str(tmp_path / "ConfigVault")}))
    monkeypatch.setattr(vault_io, "_CONFIG_FILE", config)
    monkeypatch.setenv("OBSIDIAN_VAULT", str(tmp_path / "EnvVault"))
    assert vault_io._load_vault_root() == tmp_path / "ConfigVault"


# ── resolve ─────────────────────────────────────────────────────


def test_resolve_relative(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    assert vault_io.resolve("Projects/foo.md") == tmp_path / "Projects/foo.md"


def test_resolve_absolute(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    abs_path = "/some/absolute/path.md"
    assert vault_io.resolve(abs_path) == Path(abs_path)


# ── cmd_write ───────────────────────────────────────────────────


def test_cmd_write_creates_file(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    src = tmp_path / "source.md"
    src.write_text("# Hello")
    vault_io.cmd_write("Notes/test.md", str(src))
    assert (tmp_path / "Notes/test.md").read_text() == "# Hello"


def test_cmd_write_creates_parent_dirs(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    src = tmp_path / "source.md"
    src.write_text("content")
    vault_io.cmd_write("deep/nested/dir/file.md", str(src))
    assert (tmp_path / "deep/nested/dir/file.md").exists()


# ── cmd_move ────────────────────────────────────────────────────


def test_cmd_move_file(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    src = tmp_path / "old.md"
    src.write_text("moved content")
    vault_io.cmd_move(str(src), "Notes/new.md")
    assert (tmp_path / "Notes/new.md").read_text() == "moved content"
    assert not src.exists()


def test_cmd_move_creates_parent_dirs(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    src = tmp_path / "file.md"
    src.write_text("x")
    vault_io.cmd_move(str(src), "a/b/c/file.md")
    assert (tmp_path / "a/b/c/file.md").exists()


# ── cmd_mkdir ───────────────────────────────────────────────────


def test_cmd_mkdir(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    vault_io.cmd_mkdir("Projects/new-project")
    assert (tmp_path / "Projects/new-project").is_dir()


def test_cmd_mkdir_idempotent(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    vault_io.cmd_mkdir("Projects/existing")
    vault_io.cmd_mkdir("Projects/existing")  # should not raise


# ── _ensure_icloud_downloaded ────────────────────────────────────


def test_ensure_icloud_downloaded_no_placeholder(tmp_path):
    # No placeholder — should return immediately without calling brctl
    path = tmp_path / "note.md"
    path.write_text("content")
    with patch("subprocess.run") as mock_run:
        vault_io._ensure_icloud_downloaded(path)
    mock_run.assert_not_called()


def test_ensure_icloud_downloaded_triggers_brctl(tmp_path):
    path = tmp_path / "note.md"
    placeholder = tmp_path / ".note.md.icloud"
    placeholder.touch()

    def fake_run(cmd, **kwargs):
        # simulate iCloud downloading the file
        path.write_text("downloaded content")
        placeholder.unlink()
        return MagicMock()

    with patch("subprocess.run", side_effect=fake_run):
        vault_io._ensure_icloud_downloaded(path)

    assert path.exists()


def test_ensure_icloud_downloaded_timeout(tmp_path):
    path = tmp_path / "note.md"
    (tmp_path / ".note.md.icloud").touch()
    with patch("subprocess.run", return_value=MagicMock()):
        with pytest.raises(TimeoutError):
            vault_io._ensure_icloud_downloaded(path, timeout=0.1)


# ── cmd_list ────────────────────────────────────────────────────


def test_cmd_list_empty_vault(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    vault_io.cmd_list()
    assert "empty" in capsys.readouterr().out.lower()


def test_cmd_list_shows_notes_grouped(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(vault_io, "VAULT_ROOT", tmp_path)
    (tmp_path / "Notes").mkdir()
    (tmp_path / "Notes/foo.md").write_text("x")
    (tmp_path / "Notes/bar.md").write_text("x")
    (tmp_path / "Learning").mkdir()
    (tmp_path / "Learning/topic.md").write_text("x")
    vault_io.cmd_list()
    out = capsys.readouterr().out
    assert "Notes/" in out
    assert "foo.md" in out
    assert "Learning/" in out
    assert "3 notes total" in out


# ── cmd_reindex ─────────────────────────────────────────────────


def test_cmd_reindex_calls_qmd_update_sync(tmp_path, monkeypatch):
    qmd_bin = tmp_path / "qmd"
    qmd_bin.touch()
    monkeypatch.setattr(vault_io, "QMD_BIN", qmd_bin)
    with patch("subprocess.run") as mock_run, \
         patch("subprocess.Popen") as mock_popen:
        mock_run.return_value = MagicMock(stdout="indexed", stderr="")
        vault_io.cmd_reindex()
    mock_run.assert_called_once_with([str(qmd_bin), "update"], capture_output=True, text=True)
    mock_popen.assert_called_once_with(
        [str(qmd_bin), "embed"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def test_cmd_reindex_exits_when_qmd_missing(tmp_path, monkeypatch):
    monkeypatch.setattr(vault_io, "QMD_BIN", tmp_path / "nonexistent_qmd")
    with pytest.raises(SystemExit) as exc:
        vault_io.cmd_reindex()
    assert exc.value.code == 1
