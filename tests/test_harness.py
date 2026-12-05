"""Unit and integration tests for the ErgoViz agent harness (scripts/harness/)."""

from __future__ import annotations

import io
import json
import os
import stat
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from scripts.harness import (  # noqa: E402
    adr_gate,
    agy_hook,
    cli,
    guards,
    hygiene,
    lint_changed,
    lint_runner,
    preflight,
    selfcheck,
)


def _git(repo: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-C", str(repo), *args],
        text=True,
        capture_output=True,
        check=True,
    )


def _init_temp_repo(tmp_path: Path) -> Path:
    repo = tmp_path / "repo"
    repo.mkdir()
    _git(repo, "init", "-b", "main")
    _git(repo, "config", "user.email", "test@example.com")
    _git(repo, "config", "user.name", "Test User")
    (repo / ".gitignore").write_text("docs/internal/\n/.mcp.json\n", encoding="utf-8")
    (repo / "docs" / "ADR").mkdir(parents=True)
    (repo / "src").mkdir()
    (repo / "src" / "main.mbt").write_text("fn main { () }\n", encoding="utf-8")
    (repo / "scripts").mkdir()
    (repo / "scripts" / "tool.py").write_text("print('ok')\n", encoding="utf-8")
    (repo / "tests").mkdir()
    (repo / "tests" / "test_sample.py").write_text("def test_ok(): pass\n", encoding="utf-8")
    (repo / "docdag.yaml").write_text(
        "preset: adr\ndir: docs/ADR\nid_width: 6\nfilename: '{id}.md'\n",
        encoding="utf-8",
    )
    (repo / "docs" / "ADR" / "000001.md").write_text(
        "---\ntitle: Initial\ndate: 2026-01-01\nstatus: accepted\n"
        "affected_components: [harness, repo-wide]\n---\n"
        "## Status\nAccepted\n## Context\nInit\n## Decision\nInit\n## Consequences\nInit\n",
        encoding="utf-8",
    )
    _git(repo, "add", ".")
    _git(repo, "commit", "-m", "initial")
    return repo


def _install_fake_docdag(bin_dir: Path, *, validate_rc: int = 0) -> None:
    bin_dir.mkdir(parents=True, exist_ok=True)
    script = bin_dir / "docdag"
    script.write_text(
        "#!/usr/bin/env python3\n"
        "import json, sys\n"
        "cmd = sys.argv[1] if len(sys.argv) > 1 else ''\n"
        "if cmd == 'validate':\n"
        f"    if {validate_rc} == 0:\n"
        "        print('OK: 1 docs, 0 typed edges, no cycles')\n"
        "    else:\n"
        "        print('docs/ADR/000001.md:1: ERROR broken')\n"
        f"    sys.exit({validate_rc})\n"
        "if cmd == 'query':\n"
        "    print(json.dumps([{'id': '000001', 'title': 'Initial', 'status': 'accepted', "
        "'path': 'docs/ADR/000001.md', 'fields': {'affected_components': ['harness', 'repo-wide']}}]))\n"
        "    sys.exit(0)\n"
        "sys.exit(0)\n",
        encoding="utf-8",
    )
    script.chmod(script.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _install_fake_moon(bin_dir: Path, *, rc: int = 0, log_file: Path | None = None) -> None:
    bin_dir.mkdir(parents=True, exist_ok=True)
    script = bin_dir / "moon"
    log_line = (
        f"open({str(log_file)!r}, 'a', encoding='utf-8').write(' '.join(sys.argv[1:]) + '\\n')\n"
        if log_file is not None
        else ""
    )
    script.write_text(
        "#!/usr/bin/env python3\n"
        "import sys\n"
        f"{log_line}"
        f"sys.exit({rc})\n",
        encoding="utf-8",
    )
    script.chmod(script.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _build_synthetic_repo(tmp_path: Path) -> Path:
    """Create a complete synthetic repository passing all selfcheck checks."""
    repo = tmp_path / "synthetic"
    repo.mkdir(parents=True)
    _git(repo, "init", "-b", "main")
    _git(repo, "config", "user.email", "test@example.com")
    _git(repo, "config", "user.name", "Test User")

    (repo / ".gitignore").write_text("docs/internal/\n/.mcp.json\n", encoding="utf-8")

    harness_entry = repo / "scripts" / "harness" / "ergoviz-harness"
    harness_entry.parent.mkdir(parents=True)
    harness_entry.write_text("#!/usr/bin/env python3\n", encoding="utf-8")
    harness_entry.chmod(0o755)

    lint_sh = repo / "scripts" / "lint" / "run.sh"
    lint_sh.parent.mkdir(parents=True)
    lint_sh.write_text("#!/usr/bin/env bash\nexit 0\n", encoding="utf-8")
    lint_sh.chmod(0o755)

    (repo / "docs" / "ADR").mkdir(parents=True)
    (repo / "docs" / "ADR" / "000001.md").write_text(
        "---\ntitle: Initial\ndate: 2026-01-01\nstatus: accepted\n"
        "affected_components: [harness]\n---\n"
        "## Status\nAccepted\n## Context\nInit\n## Decision\nInit\n## Consequences\nInit\n",
        encoding="utf-8",
    )

    shared = (
        "<!-- shared:critical-rules:start -->\n"
        "1. Rule one.\n"
        "2. Rule two.\n"
        "<!-- shared:critical-rules:end -->\n"
    )
    (repo / "CLAUDE.md").write_text(f"# ErgoViz\n\n{shared}", encoding="utf-8")
    (repo / "AGENTS.md").write_text(f"# AGENTS\n\n{shared}", encoding="utf-8")

    claude_settings = {
        "hooks": {
            "SessionStart": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" preflight --hook',
                        },
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" selfcheck --hook',
                        },
                    ]
                }
            ],
            "PreToolUse": [
                {
                    "matcher": "Bash",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" guard-exec',
                        },
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" guard-adr-read',
                        },
                    ],
                },
                {
                    "matcher": "Edit|Write",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" guard-protected',
                        },
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" preflight --hook',
                        },
                    ],
                },
            ],
            "Stop": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$CLAUDE_PROJECT_DIR/scripts/harness/ergoviz-harness" lint-changed --hook',
                        }
                    ]
                }
            ],
        }
    }
    (repo / ".claude").mkdir()
    (repo / ".claude" / "settings.json").write_text(
        json.dumps(claude_settings, indent=2), encoding="utf-8"
    )

    codex_hooks = {
        "hooks": {
            "SessionStart": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" preflight --hook',
                        },
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" selfcheck --hook',
                        },
                    ]
                }
            ],
            "PreToolUse": [
                {
                    "matcher": "apply_patch|Edit|Write",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" guard-protected',
                        },
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" preflight --hook',
                        },
                    ],
                },
                {
                    "matcher": "Bash",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" guard-exec',
                        },
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" guard-adr-read',
                        },
                    ],
                },
            ],
            "Stop": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" lint-changed --hook',
                        }
                    ]
                }
            ],
        }
    }
    (repo / ".codex").mkdir()
    (repo / ".codex" / "hooks.json").write_text(
        json.dumps(codex_hooks, indent=2), encoding="utf-8"
    )

    agy_hooks = {
        "ergoviz-agent-harness": {
            "SessionStart": [
                {
                    "type": "command",
                    "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook session-start',
                }
            ],
            "PreToolUse": [
                {
                    "matcher": "run_command|Bash|shell",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook pre-shell',
                        },
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook pre-adr-read',
                        },
                    ],
                },
                {
                    "matcher": "write_file|edit_file|Edit|Write",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook pre-edit',
                        }
                    ],
                },
            ],
            "PostToolUse": [
                {
                    "matcher": "write_file|edit_file|Edit|Write",
                    "hooks": [
                        {
                            "type": "command",
                            "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook post-edit',
                        }
                    ],
                }
            ],
            "Stop": [
                {
                    "type": "command",
                    "command": '"$(git rev-parse --show-toplevel)/scripts/harness/ergoviz-harness" agy-hook stop',
                }
            ],
        }
    }
    (repo / ".agents").mkdir()
    (repo / ".agents" / "hooks.json").write_text(
        json.dumps(agy_hooks, indent=2), encoding="utf-8"
    )

    for skill in sorted(selfcheck.REQUIRED_SKILLS):
        body = f"---\nname: {skill}\ndescription: Test skill {skill}\n---\n# {skill}\n"
        for root_dir in (repo / ".claude" / "skills", repo / ".agents" / "skills"):
            sdir = root_dir / skill
            sdir.mkdir(parents=True)
            (sdir / "SKILL.md").write_text(body, encoding="utf-8")

    (repo / ".agents" / "rules").mkdir(parents=True)
    (repo / ".agents" / "rules" / "task-packet.md").write_text(
        "---\ntrigger: always_on\n---\n# Task packet\n",
        encoding="utf-8",
    )
    (repo / ".agents" / "rules" / "rule-ledger.md").write_text(
        "---\n"
        "trigger: model_decision\n"
        "description: Rule ledger mapping project rules to mechanical enforcement.\n"
        "max_judgment_rules: 1\n"
        "---\n\n"
        "| ID | 規則 | 強制手段 | 由来 |\n"
        "|---|---|---|---|\n"
        "| R1 | ADR first | `scripts/harness/ergoviz-harness preflight` | [[000001]] |\n"
        "| R2 | Unified lint | `./scripts/lint/run.sh repo` | [[000001]] |\n"
        "| R3 | DocDag graph | `docdag validate` | [[000001]] |\n"
        "| R4 | MoonBit tests | `moon test` | [[000001]] |\n"
        "| R5 | English comments | 判断（コードレビューで確認） | [[000001]] |\n",
        encoding="utf-8",
    )

    (repo / ".claude" / "rules").mkdir(parents=True)
    (repo / ".github" / "workflows").mkdir(parents=True)
    (repo / ".github" / "workflows" / "ci.yml").write_text(
        "name: CI\non: [push]\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo ok\n",
        encoding="utf-8",
    )
    (repo / ".claude" / "rules" / "ci-workflows.md").write_text(
        "---\npaths:\n  - .github/workflows/*.yml\n---\n# CI workflow rules\n",
        encoding="utf-8",
    )

    _git(repo, "add", ".")
    _git(repo, "commit", "-m", "synthetic harness repo")
    return repo


# ── CLI & Lint Targets ───────────────────────────────────────────────────────


def test_cli_help_and_lint_list() -> None:
    out = io.StringIO()
    rc = cli.main(["--help"], stdout=out)
    assert rc == 0
    help_text = out.getvalue()
    for sub in (
        "preflight",
        "guard-protected",
        "guard-exec",
        "guard-adr-read",
        "adr-gate",
        "hygiene",
        "selfcheck",
        "lint-changed",
        "agy-hook",
        "lint",
    ):
        assert sub in help_text

    out_list = io.StringIO()
    assert cli.main(["lint", "--list"], stdout=out_list) == 0
    targets = out_list.getvalue().splitlines()
    assert targets == ["adr", "harness", "workflow-safety", "moonbit", "repo", "all"]


def test_lint_moonbit_is_noop_without_moon_mod_json(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}
    out = io.StringIO()
    err = io.StringIO()
    rc = lint_runner.run(["moonbit"], stdout=out, stderr=err, cwd=str(repo), env=env)
    assert rc == 0
    assert out.getvalue() == ""
    assert err.getvalue() == ""
    assert not moon_log.exists()


@pytest.mark.parametrize(
    ("manifest_name", "content"),
    [
        ("moon.mod", 'name = "ergoviz"\n'),
        ("moon.mod.json", '{"name": "ergoviz"}\n'),
    ],
)
def test_lint_moonbit_activates_with_moon_mod_manifest(
    tmp_path: Path, manifest_name: str, content: str
) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / manifest_name).write_text(content, encoding="utf-8")
    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    out = io.StringIO()
    err = io.StringIO()
    rc = lint_runner.run(["moonbit"], stdout=out, stderr=err, cwd=str(repo), env=env)
    assert rc == 0
    assert moon_log.read_text(encoding="utf-8").splitlines() == [
        "fmt --check",
        "check",
        "test",
    ]
    assert "==> [moonbit] moon fmt --check" in out.getvalue()
    assert "==> [moonbit] moon check" in out.getvalue()
    assert "==> [moonbit] moon test" in out.getvalue()

    fail_bin = tmp_path / "fail_bin"
    _install_fake_moon(fail_bin, rc=1)
    fail_env = {"PATH": f"{fail_bin}:{os.environ.get('PATH', '')}"}
    assert lint_runner.run(["moonbit"], stdout=io.StringIO(), stderr=io.StringIO(), cwd=str(repo), env=fail_env) == 1


# ── Guard: Protected Paths ───────────────────────────────────────────────────


def test_guard_protected_blocks_secrets_env_keys_and_git(tmp_path: Path) -> None:
    assert guards.check_protected_path(".env", str(tmp_path)) != ""
    assert guards.check_protected_path(".env.production", str(tmp_path)) != ""
    assert guards.check_protected_path("local.env", str(tmp_path)) != ""
    assert guards.check_protected_path("foo.key", str(tmp_path)) != ""
    assert guards.check_protected_path("cert.pem", str(tmp_path)) != ""
    assert guards.check_protected_path(".git/config", str(tmp_path)) != ""
    assert guards.check_protected_path("secrets/token.txt", str(tmp_path)) != ""
    assert guards.check_protected_path("nested/secrets/api.json", str(tmp_path)) != ""

    assert guards.check_protected_path(".env.example", str(tmp_path)) == ""
    assert guards.check_protected_path(".env.template", str(tmp_path)) == ""
    assert guards.check_protected_path(".env.sample", str(tmp_path)) == ""
    assert guards.check_protected_path("src/main.mbt", str(tmp_path)) == ""


def test_guard_protected_case_insensitive(tmp_path: Path) -> None:
    for blocked in (
        ".Env",
        ".ENV.local",
        "LOCAL.ENV",
        "cert.PEM",
        "priv.KEY",
        ".GIT",
        ".GIT/config",
        "sub/.Git/HEAD",
        "Secrets/token.txt",
        "nested/SECRETS/api.json",
    ):
        assert guards.check_protected_path(blocked, str(tmp_path)) != "", (
            f"expected {blocked!r} to be blocked"
        )

    for allowed in (
        ".ENV.EXAMPLE",
        ".Env.Template",
        ".env.SAMPLE",
    ):
        assert guards.check_protected_path(allowed, str(tmp_path)) == "", (
            f"expected {allowed!r} to be exempt"
        )


def test_guard_protected_blocks_symlink_to_env(tmp_path: Path) -> None:
    env_file = tmp_path / ".env"
    env_file.write_text("SECRET=1\n", encoding="utf-8")
    link = tmp_path / "benign.txt"
    link.symlink_to(env_file)
    assert guards.check_protected_path("benign.txt", str(tmp_path)) != ""


def test_guard_protected_hook_payload_shapes(tmp_path: Path) -> None:
    codex_patch = json.dumps(
        {
            "cwd": str(tmp_path),
            "tool_name": "apply_patch",
            "tool_input": {"command": "*** Update File: .env.local\n+SECRET=1\n"},
        }
    )
    err = io.StringIO()
    assert guards.run_guard_protected(stdin=io.StringIO(codex_patch), stderr=err) == 2
    assert ".env.local" in err.getvalue()


# ── Guard: Exec & Push ───────────────────────────────────────────────────────


@pytest.mark.parametrize(
    "cmd",
    [
        "git push origin main",
        "git -C /tmp/repo push",
        "git -C/tmp/repo push",
        "git remote add upstream https://example.com/repo.git",
        "git remote set-url origin https://example.com/a.git",
        "git remote update",
        "git fetch origin push",
        "git fetch --push origin",
        "gh pr create --title test",
        "gh pr merge 1",
        "gh workflow run ci.yml",
        "gh run rerun 12345",
        "gh run cancel 12345",
        "gh repo sync",
        "gh release create v1.0.0",
        "gh release upload v1.0.0 artifact.tar.gz",
        "git commit --no-verify -m test",
        "git commit --no-gpg-sign -m test",
        "git -C /tmp/repo merge --no-verify main",
        "pytest tests &",
        "nohup python3 -m pytest -q tests",
        "sh -c 'git push origin main'",
        "bash -c 'git commit --no-verify -m x'",
        "bash -c 'moon test &'",
        "env FOO=1 git push",
        "env FOO=1 nohup moon check",
        "xargs -I{} git push origin {}",
        "timeout 30 git push origin main",
        "nice -n 10 git push",
        "nice -n 5 nohup pytest tests",
    ],
)
def test_guard_exec_blocks_forbidden_and_wrapped_commands(cmd: str) -> None:
    msg, err = guards.check_exec_command(cmd)
    assert err == ""
    assert msg != ""


@pytest.mark.parametrize(
    "cmd",
    [
        "git status",
        "git diff --stat",
        "git fetch origin",
        "git commit -m 'Add --no-verify guard'",
        "gh run list",
        "gh run view 12345",
        "docdag validate",
        "moon check",
        "python3 -m pytest -q tests",
        "echo a && echo b",
        "python3 -m pytest -q tests 2>&1",
    ],
)
def test_guard_exec_allows_safe_commands(cmd: str) -> None:
    msg, err = guards.check_exec_command(cmd)
    assert err == ""
    assert msg == ""


def test_guard_exec_hook_blocks_argv_and_worker_daemon() -> None:
    argv_payload = json.dumps(
        {
            "tool_name": "shell",
            "tool_input": {"command": ["env", "FOO=1", "git", "commit", "--no-verify", "-m", "x"]},
        }
    )
    err = io.StringIO()
    assert guards.run_guard_exec(stdin=io.StringIO(argv_payload), stderr=err) == 2
    assert "--no-verify" in err.getvalue()

    daemon_payload = json.dumps(
        {
            "agent_id": "worker-1",
            "toolCall": {
                "name": "run_command",
                "args": {"CommandLine": "python3 -m http.server", "IsDaemon": True},
            },
        }
    )
    err2 = io.StringIO()
    assert guards.run_guard_exec(stdin=io.StringIO(daemon_payload), stderr=err2) == 2
    assert "IsDaemon=true" in err2.getvalue()


# ── Guard: ADR Read ──────────────────────────────────────────────────────────


@pytest.mark.parametrize(
    "cmd",
    [
        "cat docs/ADR/000001.md",
        "head -n 20 docs/ADR/000001.md",
        "tail -n 10 docs/ADR/000001.md",
        "less docs/ADR/000001.md",
        "sed -n '1,20p' docs/ADR/000001.md",
        "awk '{print}' docs/ADR/000001.md",
        "grep status docs/ADR/000001.md",
        "rg Decision docs/ADR",
        "find docs/ADR -name '*.md'",
        "ls -la docs/ADR",
        "cd docs/ADR && ls",
    ],
)
def test_guard_adr_read_blocks_raw_readers_and_points_to_docdag(cmd: str, tmp_path: Path) -> None:
    env = dict(os.environ)
    env.pop("ERGOVIZ_ADR_PREFLIGHT", None)

    held, reason, err = guards.evaluate_adr_read(
        cmd,
        None,
        cwd=str(tmp_path),
        session_id="sess-1",
        agent_id="main",
        env=env,
    )
    assert err == ""
    assert held is True
    assert "docdag context" in reason
    assert "docdag query --binding --fields id,title,status,path" in reason
    assert "docdag prime" in reason


@pytest.mark.parametrize(
    "cmd",
    [
        "docdag context 000001",
        "docdag query --binding --fields id,title,status,path",
        "git diff docs/ADR/000001.md",
        "git status -- docs/ADR",
        "sed -i 's/proposed/accepted/' docs/ADR/000001.md",
        "sed --in-place 's/proposed/accepted/' docs/ADR/000001.md",
        "cat docs/ADR/template.md",
        "cat README.md",
    ],
)
def test_guard_adr_read_allows_docdag_git_inplace_and_template(cmd: str, tmp_path: Path) -> None:
    env = dict(os.environ)
    env.pop("ERGOVIZ_ADR_PREFLIGHT", None)

    held, reason, err = guards.evaluate_adr_read(
        cmd,
        None,
        cwd=str(tmp_path),
        session_id="sess-1",
        agent_id="main",
        env=env,
    )
    assert err == ""
    assert held is False
    assert reason == ""


def test_guard_adr_read_kill_switch(tmp_path: Path) -> None:
    env = {**os.environ, "ERGOVIZ_ADR_PREFLIGHT": "disabled"}
    held, reason, err = guards.evaluate_adr_read(
        "cat docs/ADR/000001.md",
        None,
        cwd=str(tmp_path),
        session_id="sess-ks",
        agent_id="main",
        env=env,
    )
    assert err == ""
    assert held is False
    assert reason == ""


# ── Preflight Gate ───────────────────────────────────────────────────────────


@pytest.mark.parametrize(
    "rel_path",
    [
        "docs/notes.txt",
        "docs/ADR/000002.md",
        "docdag.yaml",
        "README.md",
        "nested/guide.md",
        "LICENSE",
        ".gitignore",
        ".worktreeinclude",
    ],
)
def test_preflight_exempt_paths(rel_path: str) -> None:
    assert preflight.is_exempt_relpath(rel_path, preflight.derive_scope_from_relpath(rel_path))


@pytest.mark.parametrize(
    "rel_path",
    [
        "tests/test_sample.py",
        "testdata/case.json",
        "fixtures/sample.txt",
        "src/foo_test.mbt",
        "src/foo_wbtest.mbt",
        "src/__snapshot__/out.txt",
    ],
)
def test_preflight_test_paths(rel_path: str) -> None:
    assert preflight.is_test_relpath(rel_path)


@pytest.mark.parametrize(
    ("rel_path", "expected_scope"),
    [
        ("moon.mod", "compiler"),
        ("moon.mod.json", "compiler"),
        ("moon.pkg", "compiler"),
        ("moon.pkg.json", "compiler"),
        ("src/moon.pkg", "compiler"),
        ("src/ir/moon.pkg", "compiler"),
        ("src/ir/moon.pkg.json", "compiler"),
        ("pkg/sub/moon.pkg", "compiler"),
        ("pkg/sub/moon.pkg.json", "compiler"),
        ("src/ir/foo.mbt", "compiler"),
        ("foo.mbt", "compiler"),
        ("src/data/table.json", "compiler"),
        ("src", "compiler"),
        ("hosts/js/ergoviz-wasm.mjs", "compiler"),
        ("hosts/wasmtime/runner.wat", "compiler"),
        ("hosts", "compiler"),
        ("docs/ADR/000001.md", "docs"),
        (".github/workflows/ci.yml", "ci"),
        (".claude/settings.json", "harness"),
        (".agents/hooks.json", "harness"),
        (".codex/hooks.json", "harness"),
        ("scripts/harness/preflight.py", "harness"),
        ("scripts/lint/run.sh", "tooling"),
        ("Makefile", "repo-wide"),
    ],
)
def test_preflight_derive_scope_from_relpath(rel_path: str, expected_scope: str) -> None:
    assert preflight.derive_scope_from_relpath(rel_path) == expected_scope


def test_preflight_blocks_compiler_paths_and_matches_compiler_binding_adr(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    fake_bin.mkdir(parents=True, exist_ok=True)
    docdag_script = fake_bin / "docdag"
    docdag_script.write_text(
        "#!/usr/bin/env python3\n"
        "import json, sys\n"
        "cmd = sys.argv[1] if len(sys.argv) > 1 else ''\n"
        "if cmd == 'validate':\n"
        "    print('OK: 1 docs, 0 typed edges, no cycles')\n"
        "    sys.exit(0)\n"
        "if cmd == 'query':\n"
        "    print(json.dumps([{'id': '000003', 'title': 'Compiler ABI', 'status': 'accepted', "
        "'path': 'docs/ADR/000003.md', 'fields': {'affected_components': ['compiler']}}]))\n"
        "    sys.exit(0)\n"
        "sys.exit(0)\n",
        encoding="utf-8",
    )
    docdag_script.chmod(0o755)
    env = {
        "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
        "HOME": str(tmp_path),
        "ERGOVIZ_ADR_PREFLIGHT_STATE_DIR": str(tmp_path / "state"),
    }

    for target in (
        "moon.mod",
        "src/ir/moon.pkg",
        "src/ir/foo.mbt",
        "hosts/js/ergoviz-wasm.mjs",
        "hosts/wasmtime/runner.wat",
    ):
        payload = json.dumps(
            {
                "hook_event_name": "PreToolUse",
                "session_id": "s-compiler",
                "cwd": str(repo),
                "tool_name": "Write",
                "tool_input": {"file_path": target},
            }
        )
        err = io.StringIO()
        rc = preflight.run(
            ["--hook"],
            stdin=io.StringIO(payload),
            stdout=io.StringIO(),
            stderr=err,
            cwd=str(repo),
            env=env,
            anchor_dir=repo,
        )
        assert rc == 2, f"expected {target} to require an ADR"
        assert "affected component(s): compiler" in err.getvalue()
        assert "[000003]" in err.getvalue()

    # MoonBit tests remain test-exempt even though their derived scope is compiler
    for test_target in ("src/ir/foo_test.mbt", "src/ir/foo_wbtest.mbt"):
        test_payload = json.dumps(
            {
                "hook_event_name": "PreToolUse",
                "session_id": "s-compiler",
                "cwd": str(repo),
                "tool_name": "Write",
                "tool_input": {"file_path": test_target},
            }
        )
        assert (
            preflight.run(
                ["--hook"],
                stdin=io.StringIO(test_payload),
                stdout=io.StringIO(),
                stderr=io.StringIO(),
                cwd=str(repo),
                env=env,
                anchor_dir=repo,
            )
            == 0
        )


def test_preflight_blocks_file_symlink_from_exempt_dir_to_production(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / "src" / "compiler").mkdir(parents=True)
    prod_file = repo / "src" / "compiler" / "compiler.mbt"
    prod_file.write_text("pub fn compile() -> Unit { () }\n", encoding="utf-8")
    _git(repo, "add", "src/compiler/compiler.mbt")
    _git(repo, "commit", "-m", "add compiler.mbt")

    # Existing file symlink in exempt docs/ pointing to production file must not bypass preflight
    alias = repo / "docs" / "alias.mbt"
    alias.symlink_to("../src/compiler/compiler.mbt")

    # Dangling file symlink in exempt docs/ pointing to a non-existent production target
    dangling = repo / "docs" / "dangling.mbt"
    dangling.symlink_to("../src/compiler/new_file.mbt")

    fake_bin = tmp_path / "bin"
    _install_fake_docdag(fake_bin, validate_rc=0)
    env = {
        "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
        "HOME": str(tmp_path),
        "ERGOVIZ_ADR_PREFLIGHT_STATE_DIR": str(tmp_path / "state"),
    }

    for link_rel, expected_real in (
        ("docs/alias.mbt", "src/compiler/compiler.mbt"),
        ("docs/dangling.mbt", "src/compiler/new_file.mbt"),
    ):
        payload = json.dumps(
            {
                "hook_event_name": "PreToolUse",
                "session_id": "s-symlink",
                "cwd": str(repo),
                "tool_name": "Edit",
                "tool_input": {"file_path": link_rel},
            }
        )
        err = io.StringIO()
        rc = preflight.run(
            ["--hook"],
            stdin=io.StringIO(payload),
            stdout=io.StringIO(),
            stderr=err,
            cwd=str(repo),
            env=env,
            anchor_dir=repo,
        )
        assert rc == 2, f"expected symlink {link_rel} -> {expected_real} to be blocked"
        assert "ADR PREFLIGHT BLOCKED" in err.getvalue()
        assert expected_real in err.getvalue()
        assert "affected component(s): compiler" in err.getvalue()


def test_preflight_blocks_prod_without_adr_and_unlocks_with_draft(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    _install_fake_docdag(fake_bin, validate_rc=0)
    env = {
        "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
        "HOME": str(tmp_path),
        "ERGOVIZ_ADR_PREFLIGHT_STATE_DIR": str(tmp_path / "state"),
    }

    prod_payload = json.dumps(
        {
            "hook_event_name": "PreToolUse",
            "session_id": "s1",
            "cwd": str(repo),
            "tool_name": "Edit",
            "tool_input": {"file_path": "src/main.mbt"},
        }
    )

    err1 = io.StringIO()
    rc1 = preflight.run(
        ["--hook"],
        stdin=io.StringIO(prod_payload),
        stdout=io.StringIO(),
        stderr=err1,
        cwd=str(repo),
        env=env,
        anchor_dir=repo,
    )
    assert rc1 == 2
    assert "ADR PREFLIGHT BLOCKED" in err1.getvalue()
    assert "[000001]" in err1.getvalue()

    # Exempt markdown and test files pass when graph is healthy
    for exempt_file in ("README.md", "LICENSE", ".gitignore", "tests/test_sample.py", "src/foo_test.mbt"):
        exempt_payload = json.dumps(
            {
                "hook_event_name": "PreToolUse",
                "session_id": "s1",
                "cwd": str(repo),
                "tool_name": "Edit",
                "tool_input": {"file_path": exempt_file},
            }
        )
        rc_ex = preflight.run(
            ["--hook"],
            stdin=io.StringIO(exempt_payload),
            stdout=io.StringIO(),
            stderr=io.StringIO(),
            cwd=str(repo),
            env=env,
            anchor_dir=repo,
        )
        assert rc_ex == 0, f"expected {exempt_file} to be exempt"

    # Drafting docs/ADR/000002.md unlocks production edit
    draft = repo / "docs" / "ADR" / "000002.md"
    draft.write_text(
        "---\ntitle: New feature\ndate: 2026-12-01\nstatus: proposed\n"
        "affected_components: [repo-wide]\n---\n"
        "## Status\nProposed\n## Context\nC\n## Decision\nD\n## Consequences\nE\n",
        encoding="utf-8",
    )
    rc2 = preflight.run(
        ["--hook"],
        stdin=io.StringIO(prod_payload),
        stdout=io.StringIO(),
        stderr=io.StringIO(),
        cwd=str(repo),
        env=env,
        anchor_dir=repo,
    )
    assert rc2 == 0

    # Deleting the draft re-locks immediately
    draft.unlink()
    rc3 = preflight.run(
        ["--hook"],
        stdin=io.StringIO(prod_payload),
        stdout=io.StringIO(),
        stderr=io.StringIO(),
        cwd=str(repo),
        env=env,
        anchor_dir=repo,
    )
    assert rc3 == 2

    # Kill switch bypasses preflight blocking
    env_disabled = {**env, "ERGOVIZ_ADR_PREFLIGHT": "disabled"}
    rc_ks = preflight.run(
        ["--hook"],
        stdin=io.StringIO(prod_payload),
        stdout=io.StringIO(),
        stderr=io.StringIO(),
        cwd=str(repo),
        env=env_disabled,
        anchor_dir=repo,
    )
    assert rc_ks == 0


def test_preflight_blocks_tests_when_graph_broken_but_allows_docs_repair(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    _install_fake_docdag(fake_bin, validate_rc=1)
    env = {
        "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
        "HOME": str(tmp_path),
        "ERGOVIZ_ADR_PREFLIGHT_STATE_DIR": str(tmp_path / "state"),
    }

    test_payload = json.dumps(
        {
            "hook_event_name": "PreToolUse",
            "session_id": "s2",
            "cwd": str(repo),
            "tool_name": "Edit",
            "tool_input": {"file_path": "tests/test_sample.py"},
        }
    )
    assert (
        preflight.run(
            ["--hook"],
            stdin=io.StringIO(test_payload),
            stdout=io.StringIO(),
            stderr=io.StringIO(),
            cwd=str(repo),
            env=env,
            anchor_dir=repo,
        )
        == 2
    )

    doc_payload = json.dumps(
        {
            "hook_event_name": "PreToolUse",
            "session_id": "s2",
            "cwd": str(repo),
            "tool_name": "Edit",
            "tool_input": {"file_path": "docs/ADR/000001.md"},
        }
    )
    assert (
        preflight.run(
            ["--hook"],
            stdin=io.StringIO(doc_payload),
            stdout=io.StringIO(),
            stderr=io.StringIO(),
            cwd=str(repo),
            env=env,
            anchor_dir=repo,
        )
        == 0
    )


def test_preflight_cli_component_filter(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    _install_fake_docdag(fake_bin, validate_rc=0)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}", "HOME": str(tmp_path)}
    out = io.StringIO()
    rc = preflight.run(
        ["--component", "harness"],
        stdout=out,
        stderr=io.StringIO(),
        cwd=str(repo),
        env=env,
        anchor_dir=repo,
    )
    assert rc == 0
    assert "000001\tInitial\tdocs/ADR/000001.md" in out.getvalue()


# ── ADR Supersedes Gate ──────────────────────────────────────────────────────


def test_adr_gate_requires_body_mention_for_new_supersedes(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    adr2 = repo / "docs" / "ADR" / "000002.md"
    adr2.write_text(
        "---\ntitle: Replace\ndate: 2026-12-01\nstatus: accepted\nsupersedes: ['000001']\n---\n"
        "## Status\nAccepted\n## Context\nNo mention here.\n## Decision\nReplace.\n## Consequences\nDone.\n",
        encoding="utf-8",
    )
    out1 = io.StringIO()
    rc1 = adr_gate.run_adr_gate(
        ["--base", "HEAD", "--dir", str(repo / "docs" / "ADR")],
        stdout=out1,
        stderr=io.StringIO(),
        cwd=str(repo),
    )
    assert rc1 == 1
    assert "never references [[000001]]" in out1.getvalue()

    adr2.write_text(
        "---\ntitle: Replace\ndate: 2026-12-01\nstatus: accepted\nsupersedes: ['000001']\n---\n"
        "## Status\nAccepted\n## Context\nReplaces [[000001]].\n## Decision\nReplace.\n## Consequences\nDone.\n",
        encoding="utf-8",
    )
    out2 = io.StringIO()
    rc2 = adr_gate.run_adr_gate(
        ["--base", "HEAD", "--dir", str(repo / "docs" / "ADR")],
        stdout=out2,
        stderr=io.StringIO(),
        cwd=str(repo),
    )
    assert rc2 == 0


# ── Hygiene ──────────────────────────────────────────────────────────────────


def test_hygiene_detects_zero_byte_binary_and_internal_violations(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    findings_clean, _ = hygiene.check_hygiene(repo)
    assert findings_clean == []

    (repo / "empty_bad.txt").write_bytes(b"")
    (repo / "stray_bin").write_bytes(b"\x7fELF\x02\x01\x01\x00")
    (repo / "pkg").mkdir()
    (repo / "pkg" / "__init__.py").write_bytes(b"")

    findings, _ = hygiene.check_hygiene(repo)
    codes = {f.code for f in findings}
    assert "HYGIENE-ZERO-UNTRACKED" in codes
    assert "HYGIENE-BINARY" in codes
    assert not any(f.path == "pkg/__init__.py" for f in findings)

    # Removing docs/internal/ from .gitignore triggers HYGIENE-INTERNAL-UNIGNORED
    (repo / ".gitignore").write_text("/.mcp.json\n", encoding="utf-8")
    (repo / "docs" / "internal").mkdir(parents=True)
    (repo / "docs" / "internal" / "secret.md").write_text("private\n", encoding="utf-8")
    _git(repo, "add", "-f", "docs/internal/secret.md")

    findings2, _ = hygiene.check_hygiene(repo)
    codes2 = {f.code for f in findings2}
    assert "HYGIENE-INTERNAL-TRACKED" in codes2
    assert "HYGIENE-INTERNAL-UNIGNORED" in codes2


def test_hygiene_detects_wasm_binary_and_honors_allowlist(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / ".gitignore").write_text("docs/internal/\n/.mcp.json\ntarget/\n", encoding="utf-8")
    _git(repo, "add", ".gitignore")
    _git(repo, "commit", "-m", "ignore target")

    # Ignored build artifacts do not fail hygiene
    (repo / "target").mkdir()
    (repo / "target" / "app.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00")
    clean_findings, _ = hygiene.check_hygiene(repo)
    assert clean_findings == []

    # Untracked and staged WebAssembly binaries outside ignored dirs fail hygiene
    (repo / "stray.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00")
    (repo / "fixtures").mkdir()
    (repo / "fixtures" / "sample.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00")
    (repo / "staged_blob").write_bytes(b"\x00asm\x01\x00\x00\x00")
    _git(repo, "add", "staged_blob")

    findings, _ = hygiene.check_hygiene(repo)
    wasm_findings = [f for f in findings if f.code == "HYGIENE-BINARY"]
    assert {f.path for f in wasm_findings} == {"stray.wasm", "fixtures/sample.wasm", "staged_blob"}
    assert all("WebAssembly binary" in f.detail for f in wasm_findings)

    # Allowlist omitting [wasm_binary] defaults to empty list
    allow_no_wasm = tmp_path / "no_wasm.toml"
    allow_no_wasm.write_text(
        '[untracked_empty]\nglobs = ["**/__init__.py"]\n',
        encoding="utf-8",
    )
    findings_no_wasm, _ = hygiene.check_hygiene(repo, allowlist=allow_no_wasm)
    assert {f.path for f in findings_no_wasm if f.code == "HYGIENE-BINARY"} == {
        "stray.wasm",
        "fixtures/sample.wasm",
        "staged_blob",
    }

    # Explicit [wasm_binary] allowlist exempts matching WASM fixtures only, not ELF or other WASM files
    (repo / "fixtures" / "fake_elf.wasm").write_bytes(b"\x7fELF\x02\x01\x01\x00")
    allow_with_wasm = tmp_path / "with_wasm.toml"
    allow_with_wasm.write_text(
        '[untracked_empty]\nglobs = ["**/__init__.py"]\n\n'
        '[wasm_binary]\nglobs = ["fixtures/**/*.wasm"]\n',
        encoding="utf-8",
    )
    findings_allow, _ = hygiene.check_hygiene(repo, allowlist=allow_with_wasm)
    binary_by_path = {f.path: f.detail for f in findings_allow if f.code == "HYGIENE-BINARY"}
    assert "fixtures/sample.wasm" not in binary_by_path
    assert "stray.wasm" in binary_by_path
    assert "staged_blob" in binary_by_path
    assert "fixtures/fake_elf.wasm" in binary_by_path
    assert "ELF binary" in binary_by_path["fixtures/fake_elf.wasm"]

    # Invalid [wasm_binary].globs raises ValueError
    allow_bad_wasm = tmp_path / "bad_wasm.toml"
    allow_bad_wasm.write_text(
        '[untracked_empty]\nglobs = ["**/__init__.py"]\n\n'
        '[wasm_binary]\nglobs = [""]\n',
        encoding="utf-8",
    )
    with pytest.raises(ValueError, match="wasm_binary"):
        hygiene.check_hygiene(repo, allowlist=allow_bad_wasm)


def test_hygiene_passes_on_repository_root_allowlist() -> None:
    repo_allowlist = REPO_ROOT / "scripts" / "lint" / "empty_file_allowlist.toml"
    allow_cfg = hygiene._load_allowlist(REPO_ROOT, repo_allowlist)
    assert len(allow_cfg.untracked_empty) >= 3
    assert allow_cfg.wasm_binary == ()


def test_hygiene_detects_tracked_committed_wasm_and_honors_allowlist(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / "fixtures").mkdir()
    (repo / "fixtures" / "committed.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00")
    (repo / "stray_committed.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00")
    (repo / "fixtures" / "committed_elf.wasm").write_bytes(b"\x7fELF\x02\x01\x01\x00")
    _git(repo, "add", "fixtures/committed.wasm", "stray_committed.wasm", "fixtures/committed_elf.wasm")
    _git(repo, "commit", "-m", "commit binaries")

    # Clean committed worktree (no untracked, no staged) must still flag tracked binaries
    findings, _ = hygiene.check_hygiene(repo)
    by_path = {f.path: f.detail for f in findings if f.code == "HYGIENE-BINARY"}
    assert set(by_path) == {
        "fixtures/committed.wasm",
        "stray_committed.wasm",
        "fixtures/committed_elf.wasm",
    }
    assert "WebAssembly binary" in by_path["fixtures/committed.wasm"]
    assert "WebAssembly binary" in by_path["stray_committed.wasm"]
    assert "ELF binary" in by_path["fixtures/committed_elf.wasm"]

    # Matching [wasm_binary].globs exempts only committed WebAssembly binaries, not ELF or unmatched WASM
    allow = tmp_path / "wasm_allow.toml"
    allow.write_text(
        '[untracked_empty]\nglobs = ["**/__init__.py"]\n\n'
        '[wasm_binary]\nglobs = ["fixtures/**/*.wasm"]\n',
        encoding="utf-8",
    )
    findings_allow, _ = hygiene.check_hygiene(repo, allowlist=allow)
    allow_by_path = {f.path: f.detail for f in findings_allow if f.code == "HYGIENE-BINARY"}
    assert "fixtures/committed.wasm" not in allow_by_path
    assert "stray_committed.wasm" in allow_by_path
    assert "fixtures/committed_elf.wasm" in allow_by_path


# ── Selfcheck (Synthetic Tree) ───────────────────────────────────────────────


def test_selfcheck_passes_on_synthetic_repo(tmp_path: Path) -> None:
    repo = _build_synthetic_repo(tmp_path)
    findings, meta = selfcheck.run_selfcheck(repo)
    assert findings == [], f"unexpected findings: {findings}"
    assert meta["claude_hooks"] > 0
    assert meta["codex_hooks"] > 0
    assert meta["agy_hooks"] > 0
    assert meta["shared_blocks"] == 1

    out = io.StringIO()
    assert selfcheck.run(["--root", str(repo)], stdout=out) == 0
    assert "agent_harness_selfcheck: OK" in out.getvalue()

    hook_out = io.StringIO()
    assert selfcheck.run(["--root", str(repo), "--hook"], stdout=hook_out) == 0
    assert "agent_harness_selfcheck: OK" in hook_out.getvalue()


def test_selfcheck_detects_contract_violations(tmp_path: Path) -> None:
    # 1. Unknown subcommand in Claude settings
    repo1 = _build_synthetic_repo(tmp_path / "c1")
    settings_path = repo1 / ".claude" / "settings.json"
    settings_path.write_text(
        settings_path.read_text(encoding="utf-8").replace("guard-exec", "crate-deps"),
        encoding="utf-8",
    )
    f1, _ = selfcheck.run_selfcheck(repo1)
    assert any("unknown harness subcommand 'crate-deps'" in f.message for f in f1)

    # --hook prints compact report and exits 0; non-hook exits 1
    hook_out = io.StringIO()
    assert selfcheck.run(["--root", str(repo1), "--hook"], stdout=hook_out) == 0
    assert "agent_harness_selfcheck_FAILED" in hook_out.getvalue()
    assert selfcheck.run(["--root", str(repo1)], stdout=io.StringIO()) == 1

    # 2. Extra top-level key in .agents/hooks.json
    repo2 = _build_synthetic_repo(tmp_path / "c2")
    agy_path = repo2 / ".agents" / "hooks.json"
    agy_cfg = json.loads(agy_path.read_text(encoding="utf-8"))
    agy_cfg["extra-key"] = {"Stop": []}
    agy_path.write_text(json.dumps(agy_cfg), encoding="utf-8")
    f2, _ = selfcheck.run_selfcheck(repo2)
    assert any("single top-level key 'ergoviz-agent-harness'" in f.message for f in f2)

    # 3. Drifted skill and mismatched SKILL.md name
    repo3 = _build_synthetic_repo(tmp_path / "c3")
    (repo3 / ".agents" / "skills" / "reload" / "SKILL.md").write_text(
        "---\nname: reload\ndescription: drifted\n---\n", encoding="utf-8"
    )
    (repo3 / ".claude" / "skills" / "tdd-workflow" / "SKILL.md").write_text(
        "---\nname: wrong-name\ndescription: x\n---\n", encoding="utf-8"
    )
    (repo3 / ".agents" / "skills" / "tdd-workflow" / "SKILL.md").write_text(
        "---\nname: wrong-name\ndescription: x\n---\n", encoding="utf-8"
    )
    f3, _ = selfcheck.run_selfcheck(repo3)
    assert any("drifted" in f.message for f in f3)
    assert any("does not match directory 'tdd-workflow'" in f.message for f in f3)

    # 4. Shared block drift
    repo4 = _build_synthetic_repo(tmp_path / "c4")
    (repo4 / "AGENTS.md").write_text(
        "# AGENTS\n\n<!-- shared:critical-rules:start -->\n1. Changed.\n<!-- shared:critical-rules:end -->\n",
        encoding="utf-8",
    )
    f4, _ = selfcheck.run_selfcheck(repo4)
    assert any("differs from CLAUDE.md" in f.message for f in f4)

    # 5. Invalid agy rule trigger frontmatter
    repo5 = _build_synthetic_repo(tmp_path / "c5")
    (repo5 / ".agents" / "rules" / "bad.md").write_text(
        "---\ntrigger: glob\n---\n# missing globs\n", encoding="utf-8"
    )
    f5, _ = selfcheck.run_selfcheck(repo5)
    assert any("requires non-empty `globs`" in f.message for f in f5)

    # 6. Rule ledger: bad ADR reference and wrong judgment count
    repo6 = _build_synthetic_repo(tmp_path / "c6")
    ledger = repo6 / ".agents" / "rules" / "rule-ledger.md"
    ledger.write_text(
        ledger.read_text(encoding="utf-8")
        .replace("max_judgment_rules: 1", "max_judgment_rules: 0")
        .replace("[[000001]]", "[[999999]]"),
        encoding="utf-8",
    )
    f6, _ = selfcheck.run_selfcheck(repo6)
    assert any("unknown ADR reference 999999" in f.message for f in f6)
    assert any("judgment rule count (1) != max_judgment_rules (0)" in f.message for f in f6)

    # 7. Missing /.mcp.json in .gitignore & non-executable harness entry
    repo7 = _build_synthetic_repo(tmp_path / "c7")
    (repo7 / ".gitignore").write_text("docs/internal/\n", encoding="utf-8")
    (repo7 / "scripts" / "harness" / "ergoviz-harness").chmod(0o644)
    f7, _ = selfcheck.run_selfcheck(repo7)
    assert any("/.mcp.json" in f.message for f in f7)
    assert any("not executable" in f.message for f in f7)


def test_selfcheck_passes_on_repository_root() -> None:
    findings, meta = selfcheck.run_selfcheck(REPO_ROOT)
    assert findings == [], f"repository selfcheck findings: {findings}"
    assert meta["shared_blocks"] == 1


# ── Workflow Safety & lint-changed ───────────────────────────────────────────


def test_workflow_safety_checks_static_rules(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    wf_dir = repo / ".github" / "workflows"
    wf_dir.mkdir(parents=True)
    (wf_dir / "bad.yml").write_text(
        "name: Bad\n"
        "on:\n"
        "  pull_request_target:\n"
        "jobs:\n"
        "  j:\n"
        "    runs-on: ubuntu-latest\n"
        "    steps:\n"
        "      - run: false || true\n"
        "      - continue-on-error: true\n"
        "        run: echo x\n",
        encoding="utf-8",
    )
    # Use empty PATH so only static checks run deterministically
    out = io.StringIO()
    rc = lint_runner.check_workflow_safety(repo, out, env={"PATH": ""})
    assert rc == 1
    assert "pull_request_target" in out.getvalue()
    assert "swallows command/step failure" in out.getvalue()

    (wf_dir / "bad.yml").write_text(
        "name: Good\n"
        "on: [push]\n"
        "jobs:\n"
        "  j:\n"
        "    runs-on: ubuntu-latest\n"
        "    steps:\n"
        "      # swallow-ok: diagnostic output is optional in CI logs\n"
        "      - run: echo ok || true\n",
        encoding="utf-8",
    )
    out2 = io.StringIO()
    rc2 = lint_runner.check_workflow_safety(repo, out2, env={"PATH": ""})
    assert rc2 == 0


def test_lint_changed_runs_moon_only_with_moon_mod_json(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    (repo / "src" / "main.mbt").write_text("fn main { let _ = 1 }\n", encoding="utf-8")
    errors_no_mod = lint_changed.check_changed(repo, env=env)
    assert errors_no_mod == []
    assert not moon_log.exists()

    (repo / "moon.mod.json").write_text('{"name": "ergoviz"}\n', encoding="utf-8")
    errors_with_mod = lint_changed.check_changed(repo, env=env)
    assert errors_with_mod == []
    logged = moon_log.read_text(encoding="utf-8").splitlines()
    assert "fmt --check" in logged
    assert "check" in logged


@pytest.mark.parametrize(
    "changed_rel",
    [
        "moon.mod",
        "moon.pkg",
        "src/ir/moon.pkg",
        "moon.pkg.json",
        "src/ir/moon.pkg.json",
        "src/ir/node.mbt",
    ],
)
def test_lint_changed_activates_with_moon_mod_and_detects_moon_pkg(
    tmp_path: Path, changed_rel: str
) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / "moon.mod").write_text('name = "ergoviz"\n', encoding="utf-8")
    _git(repo, "add", "moon.mod")
    _git(repo, "commit", "-m", "add moon.mod")

    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    target = repo / changed_rel
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("// updated\n", encoding="utf-8")

    errors = lint_changed.check_changed(repo, env=env)
    assert errors == []
    logged = moon_log.read_text(encoding="utf-8").splitlines()
    assert logged == ["fmt --check", "check"]


def test_lint_changed_skips_moon_without_root_manifest_even_for_moon_pkg(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    (repo / "src" / "moon.pkg").write_text("import {}\n", encoding="utf-8")
    errors = lint_changed.check_changed(repo, env=env)
    assert errors == []
    assert not moon_log.exists()


def test_lint_changed_ignores_non_moonbit_changes_when_moon_mod_exists(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / "moon.mod").write_text('name = "ergoviz"\n', encoding="utf-8")
    _git(repo, "add", "moon.mod")
    _git(repo, "commit", "-m", "add moon.mod")

    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    (repo / "README.md").write_text("# Docs\n", encoding="utf-8")
    errors = lint_changed.check_changed(repo, env=env)
    assert errors == []
    assert not moon_log.exists()


def test_lint_changed_reports_moon_errors_with_moon_mod_and_detects_moon_pkg_with_json_manifest(
    tmp_path: Path,
) -> None:
    repo = _init_temp_repo(tmp_path)
    (repo / "moon.mod.json").write_text('{"name": "ergoviz"}\n', encoding="utf-8")
    _git(repo, "add", "moon.mod.json")
    _git(repo, "commit", "-m", "add moon.mod.json")

    fail_bin = tmp_path / "fail_bin"
    moon_log = tmp_path / "moon_fail.log"
    _install_fake_moon(fail_bin, rc=1, log_file=moon_log)
    env = {"PATH": f"{fail_bin}:{os.environ.get('PATH', '')}"}

    (repo / "src" / "ir").mkdir(parents=True)
    (repo / "src" / "ir" / "moon.pkg").write_text("import {}\n", encoding="utf-8")
    errors = lint_changed.check_changed(repo, env=env)
    assert any("moon fmt --check failed" in e for e in errors)
    assert any("moon check failed" in e for e in errors)
    assert moon_log.read_text(encoding="utf-8").splitlines() == ["fmt --check", "check"]


# ── Antigravity Hook Adapter ─────────────────────────────────────────────────


def test_agy_hook_payload_shapes_and_exit_zero(tmp_path: Path) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    _install_fake_docdag(fake_bin, validate_rc=0)
    env = {
        "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
        "HOME": str(tmp_path),
        "ERGOVIZ_ADR_PREFLIGHT_STATE_DIR": str(tmp_path / "state"),
    }

    # Malformed stdin -> exit 0 + decision=deny
    out = io.StringIO()
    assert agy_hook.run(["pre-shell"], stdin=io.StringIO("not-json"), stdout=out, env=env) == 0
    assert json.loads(out.getvalue())["decision"] == "deny"

    # Push command -> exit 0 + decision=deny
    out2 = io.StringIO()
    payload2 = json.dumps(
        {
            "toolCall": {
                "name": "run_command",
                "args": {"CommandLine": "git push origin main"},
            },
            "cwd": str(repo),
        }
    )
    assert agy_hook.run(["pre-shell"], stdin=io.StringIO(payload2), stdout=out2, env=env) == 0
    assert json.loads(out2.getvalue())["decision"] == "deny"

    # ADR shell read -> exit 0 + decision=deny pointing to docdag
    out_adr = io.StringIO()
    payload_adr = json.dumps(
        {
            "toolCall": {
                "name": "run_command",
                "args": {"CommandLine": "cat docs/ADR/000001.md"},
            },
            "cwd": str(repo),
        }
    )
    assert agy_hook.run(["pre-adr-read"], stdin=io.StringIO(payload_adr), stdout=out_adr, env=env) == 0
    adr_resp = json.loads(out_adr.getvalue())
    assert adr_resp["decision"] == "deny"
    assert "docdag context 000001" in adr_resp["reason"]

    # Artifact directory edit bypasses ADR preflight, still blocks .env
    art_dir = tmp_path / "artifacts"
    art_dir.mkdir()
    out3 = io.StringIO()
    payload3 = json.dumps(
        {
            "toolCall": {
                "name": "write_file",
                "args": {"Path": str(art_dir / "plan.md"), "Content": "# Plan\n"},
            },
            "artifactDirectoryPath": str(art_dir),
            "cwd": str(repo),
        }
    )
    assert agy_hook.run(["pre-edit"], stdin=io.StringIO(payload3), stdout=out3, env=env) == 0
    assert json.loads(out3.getvalue())["decision"] == "allow"

    out3b = io.StringIO()
    payload3b = json.dumps(
        {
            "toolCall": {
                "name": "write_file",
                "args": {"Path": str(art_dir / ".env"), "Content": "SECRET=1\n"},
            },
            "artifactDirectoryPath": str(art_dir),
            "cwd": str(repo),
        }
    )
    assert agy_hook.run(["pre-edit"], stdin=io.StringIO(payload3b), stdout=out3b, env=env) == 0
    assert json.loads(out3b.getvalue())["decision"] == "deny"

    # post-edit is a no-op returning {}
    out_post = io.StringIO()
    payload_post = json.dumps(
        {
            "toolCall": {
                "name": "write_file",
                "args": {"Path": str(repo / "src" / "main.mbt"), "Content": "fn main {}\n"},
            },
            "cwd": str(repo),
        }
    )
    assert agy_hook.run(["post-edit"], stdin=io.StringIO(payload_post), stdout=out_post, env=env) == 0
    assert json.loads(out_post.getvalue()) == {}

    # stop allows clean repo, continues on broken Python file, allows when continuationActive=true
    out_stop_ok = io.StringIO()
    assert (
        agy_hook.run(
            ["stop"],
            stdin=io.StringIO(json.dumps({"cwd": str(repo)})),
            stdout=out_stop_ok,
            env=env,
        )
        == 0
    )
    assert json.loads(out_stop_ok.getvalue())["decision"] == "allow"

    (repo / "scripts" / "tool.py").write_text("def broken(:\n", encoding="utf-8")
    out_stop_bad = io.StringIO()
    assert (
        agy_hook.run(
            ["stop"],
            stdin=io.StringIO(json.dumps({"cwd": str(repo)})),
            stdout=out_stop_bad,
            env=env,
        )
        == 0
    )
    stop_bad = json.loads(out_stop_bad.getvalue())
    assert stop_bad["decision"] == "continue"
    assert "python syntax error" in stop_bad["reason"]

    out_stop_cont = io.StringIO()
    assert (
        agy_hook.run(
            ["stop"],
            stdin=io.StringIO(json.dumps({"cwd": str(repo), "continuationActive": True})),
            stdout=out_stop_cont,
            env=env,
        )
        == 0
    )
    assert json.loads(out_stop_cont.getvalue())["decision"] == "allow"


@pytest.mark.parametrize(
    ("manifest_name", "content"),
    [
        ("moon.mod", 'name = "ergoviz"\n'),
        ("moon.mod.json", '{"name": "ergoviz"}\n'),
    ],
)
def test_agy_hook_post_edit_runs_moon_fmt_with_moon_mod_or_json(
    tmp_path: Path, manifest_name: str, content: str
) -> None:
    repo = _init_temp_repo(tmp_path)
    fake_bin = tmp_path / "bin"
    moon_log = tmp_path / "moon.log"
    _install_fake_moon(fake_bin, rc=0, log_file=moon_log)
    env = {"PATH": f"{fake_bin}:{os.environ.get('PATH', '')}"}

    mbt_payload = json.dumps(
        {
            "toolCall": {
                "name": "write_file",
                "args": {"Path": str(repo / "src" / "main.mbt"), "Content": "fn main {}\n"},
            },
            "cwd": str(repo),
        }
    )

    # Without root manifest, post-edit does not invoke moon fmt
    out_noop = io.StringIO()
    assert agy_hook.run(["post-edit"], stdin=io.StringIO(mbt_payload), stdout=out_noop, env=env) == 0
    assert json.loads(out_noop.getvalue()) == {}
    assert not moon_log.exists()

    # With moon.mod or moon.mod.json, post-edit runs moon fmt for .mbt edits only
    (repo / manifest_name).write_text(content, encoding="utf-8")

    md_payload = json.dumps(
        {
            "toolCall": {
                "name": "write_file",
                "args": {"Path": str(repo / "README.md"), "Content": "# Docs\n"},
            },
            "cwd": str(repo),
        }
    )
    out_md = io.StringIO()
    assert agy_hook.run(["post-edit"], stdin=io.StringIO(md_payload), stdout=out_md, env=env) == 0
    assert json.loads(out_md.getvalue()) == {}
    assert not moon_log.exists()

    out_mbt = io.StringIO()
    assert agy_hook.run(["post-edit"], stdin=io.StringIO(mbt_payload), stdout=out_mbt, env=env) == 0
    assert json.loads(out_mbt.getvalue()) == {}
    assert moon_log.read_text(encoding="utf-8").splitlines() == ["fmt"]
