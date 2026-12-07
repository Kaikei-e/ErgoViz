"""Version single-source-of-truth and release helper tests (ADR-000010)."""

from __future__ import annotations

import importlib.util
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
MOON_MOD = REPO_ROOT / "moon.mod"
CLI = REPO_ROOT / "hosts" / "js" / "cli.mjs"
RELEASE_VERSION_PY = REPO_ROOT / "scripts" / "release" / "version.py"
CHANGELOG = REPO_ROOT / "CHANGELOG.md"


def _load_release_version_module():
    spec = importlib.util.spec_from_file_location(
        "ergoviz_release_version", RELEASE_VERSION_PY
    )
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_moon_mod_declares_semver_version() -> None:
    text = MOON_MOD.read_text(encoding="utf-8")
    assert 'version = "0.2.0"' in text


def test_cli_version_matches_moon_mod() -> None:
    mod = _load_release_version_module()
    expected = mod.read_moon_mod_version(MOON_MOD)
    proc = subprocess.run(
        ["node", str(CLI), "--version"],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, proc.stderr
    assert proc.stdout.strip() == f"ergoviz {expected}"
    assert proc.stderr == ""


def test_check_tag_accepts_matching_v_prefix() -> None:
    mod = _load_release_version_module()
    version = mod.read_moon_mod_version(MOON_MOD)
    assert mod.check_tag_matches_version(f"v{version}", version) is None


def test_check_tag_rejects_mismatch() -> None:
    mod = _load_release_version_module()
    err = mod.check_tag_matches_version("v9.9.9", "0.1.0")
    assert err is not None
    assert "9.9.9" in err
    assert "0.1.0" in err


def test_extract_changelog_section_for_current_version() -> None:
    mod = _load_release_version_module()
    version = mod.read_moon_mod_version(MOON_MOD)
    section = mod.extract_changelog_section(
        CHANGELOG.read_text(encoding="utf-8"), version
    )
    assert section.startswith(f"## [{version}]")
    assert "### Added" in section


def test_release_version_cli_check_tag() -> None:
    mod = _load_release_version_module()
    version = mod.read_moon_mod_version(MOON_MOD)
    proc_ok = subprocess.run(
        [
            sys.executable,
            str(RELEASE_VERSION_PY),
            "check-tag",
            f"v{version}",
            "--moon-mod",
            str(MOON_MOD),
        ],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc_ok.returncode == 0, proc_ok.stderr

    proc_bad = subprocess.run(
        [
            sys.executable,
            str(RELEASE_VERSION_PY),
            "check-tag",
            "v0.0.0",
            "--moon-mod",
            str(MOON_MOD),
        ],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc_bad.returncode != 0


def test_release_version_cli_extract_changelog(tmp_path: Path) -> None:
    mod = _load_release_version_module()
    version = mod.read_moon_mod_version(MOON_MOD)
    out_path = tmp_path / "notes.md"
    proc = subprocess.run(
        [
            sys.executable,
            str(RELEASE_VERSION_PY),
            "extract-changelog",
            version,
            "--changelog",
            str(CHANGELOG),
            "--output",
            str(out_path),
        ],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, proc.stderr
    notes = out_path.read_text(encoding="utf-8")
    assert notes.startswith(f"## [{version}]")
