"""Canonical unified lint runner (`./scripts/lint/run.sh <target>`)."""

from __future__ import annotations

import os
import py_compile
import re
import shutil
import sys
from pathlib import Path
from typing import TextIO

from .adr_gate import run_adr_lint
from .common import resolve_repo_root, run_cmd
from .hygiene import run as run_hygiene
from .selfcheck import run as run_selfcheck

TARGETS: tuple[str, ...] = (
    "adr",
    "harness",
    "workflow-safety",
    "moonbit",
    "repo",
    "all",
)

ELEVATED_TRIGGER_RE = re.compile(r"^\s*(?:pull_request_target|workflow_run)\s*:")
SWALLOW_RE = re.compile(r"(?:\|\|\s*(?:true|:|echo\b|exit\s+0)|continue-on-error\s*:\s*true)")
SWALLOW_OK_RE = re.compile(r"#\s*swallow-ok\s*:\s*\S.{9,}")
MOONBIT_ROOT_MANIFESTS: tuple[str, ...] = ("moon.mod", "moon.mod.json")


def has_moonbit_module(repo_root: Path) -> bool:
    """Return True when a MoonBit root manifest exists at repo_root."""
    return any((repo_root / name).is_file() for name in MOONBIT_ROOT_MANIFESTS)


def check_workflow_safety(
    repo_root: Path,
    stdout: TextIO,
    *,
    stderr: TextIO | None = None,
    env: dict[str, str] | None = None,
) -> int:
    """Enforce GitHub Actions safety rules, actionlint, and zizmor on .github/workflows/."""
    err = sys.stderr if stderr is None else stderr
    eff_env = dict(os.environ) if env is None else dict(env)
    wf_dir = repo_root / ".github" / "workflows"
    if not wf_dir.is_dir():
        stdout.write("OK: no .github/workflows directory\n")
        return 0

    wf_files = [
        path
        for path in sorted(wf_dir.iterdir())
        if path.suffix in (".yml", ".yaml") and path.is_file()
    ]
    if not wf_files:
        stdout.write("OK: no workflow files in .github/workflows\n")
        return 0

    rc = 0
    findings: list[str] = []
    for path in wf_files:
        rel = path.relative_to(repo_root).as_posix()
        lines = path.read_text(encoding="utf-8").splitlines()
        for idx, line in enumerate(lines, start=1):
            stripped = line.lstrip()
            if stripped.startswith("#"):
                continue
            if ELEVATED_TRIGGER_RE.match(line):
                findings.append(
                    f"{rel}:{idx}: forbidden elevated-trust trigger (`pull_request_target` / `workflow_run`)"
                )
            if SWALLOW_RE.search(line):
                prev_non_blank = ""
                for prev_idx in range(idx - 2, -1, -1):
                    if lines[prev_idx].strip():
                        prev_non_blank = lines[prev_idx]
                        break
                if not (SWALLOW_OK_RE.search(line) or SWALLOW_OK_RE.search(prev_non_blank)):
                    findings.append(
                        f"{rel}:{idx}: swallows command/step failure without `# swallow-ok: <reason (>=10 chars)>`"
                    )
    if findings:
        for f in findings:
            stdout.write(f"VIOLATION {f}\n")
        rc = 1

    path_env = eff_env.get("PATH", "")
    if shutil.which("actionlint", path=path_env):
        stdout.write("==> [workflow-safety] actionlint\n")
        al_res = run_cmd(
            ["actionlint", *[str(p.relative_to(repo_root)) for p in wf_files]],
            cwd=repo_root,
            env=eff_env,
        )
        if al_res.stdout:
            stdout.write(al_res.stdout)
        if al_res.stderr:
            err.write(al_res.stderr)
        if al_res.returncode != 0:
            rc = 1

    if shutil.which("zizmor", path=path_env):
        stdout.write("==> [workflow-safety] zizmor\n")
        zm_res = run_cmd(
            ["zizmor", ".github/workflows"],
            cwd=repo_root,
            env=eff_env,
        )
        if zm_res.stdout:
            stdout.write(zm_res.stdout)
        if zm_res.stderr:
            err.write(zm_res.stderr)
        if zm_res.returncode != 0:
            rc = 1

    if rc == 0:
        stdout.write("OK: workflow-safety clean\n")
    return rc


def _run_moonbit(repo_root: Path, out: TextIO, err: TextIO, env: dict[str, str]) -> int:
    if not has_moonbit_module(repo_root):
        return 0
    rc = 0
    for label, cmd in (
        ("moon fmt --check", ["moon", "fmt", "--check"]),
        ("moon check", ["moon", "check"]),
        ("moon test", ["moon", "test"]),
    ):
        out.write(f"==> [moonbit] {label}\n")
        res = run_cmd(cmd, cwd=repo_root, env=env, timeout=300)
        if res.stdout:
            out.write(res.stdout)
        if res.stderr:
            err.write(res.stderr)
        if res.not_found or res.returncode != 0:
            rc = 1
    return rc


def _run_python_compile(repo_root: Path, out: TextIO, err: TextIO) -> int:
    py_files: list[Path] = []
    for sub in ("scripts", "tests"):
        base = repo_root / sub
        if base.is_dir():
            for p in sorted(base.rglob("*.py")):
                if "__pycache__" not in p.parts:
                    py_files.append(p)
    out.write(f"==> [harness] py_compile ({len(py_files)} files)\n")
    rc = 0
    for p in py_files:
        try:
            py_compile.compile(str(p), doraise=True)
        except py_compile.PyCompileError as exc:
            err.write(f"syntax error: {exc}\n")
            rc = 1
    return rc


def _run_harness(repo_root: Path, out: TextIO, err: TextIO, env: dict[str, str]) -> int:
    rc = 0
    out.write("==> [harness] selfcheck\n")
    if run_selfcheck(["--root", str(repo_root)], stdout=out, stderr=err, env=env) != 0:
        rc = 1
    if _run_python_compile(repo_root, out, err) != 0:
        rc = 1
    test_file = repo_root / "tests" / "test_harness.py"
    if (
        test_file.is_file()
        and not env.get("PYTEST_CURRENT_TEST")
        and shutil.which("pytest", path=env.get("PATH", ""))
    ):
        out.write("==> [harness] pytest tests/test_harness.py\n")
        r = run_cmd(
            ["pytest", "tests/test_harness.py", "-v", "--tb=short"],
            cwd=repo_root,
            env=env,
        )
        if r.stdout:
            out.write(r.stdout)
        if r.stderr:
            err.write(r.stderr)
        if r.returncode != 0:
            rc = 1
    return rc


def _run_repo(repo_root: Path, out: TextIO, err: TextIO, env: dict[str, str]) -> int:
    rc = 0
    if run_adr_lint(repo_root, stdout=out, stderr=err, env=env) != 0:
        rc = 1
    if _run_harness(repo_root, out, err, env) != 0:
        rc = 1
    if check_workflow_safety(repo_root, out, stderr=err, env=env) != 0:
        rc = 1
    if _run_moonbit(repo_root, out, err, env) != 0:
        rc = 1
    if run_hygiene(["--repo-root", str(repo_root)], stdout=out, stderr=err, env=env) != 0:
        rc = 1
    return rc


def run(
    args: list[str],
    *,
    stdout: TextIO | None = None,
    stderr: TextIO | None = None,
    cwd: str | None = None,
    env: dict[str, str] | None = None,
) -> int:
    out = sys.stdout if stdout is None else stdout
    err = sys.stderr if stderr is None else stderr
    eff_env = dict(os.environ) if env is None else dict(env)

    if not args or args[0] in ("-h", "--help"):
        out.write(
            "usage: ./scripts/lint/run.sh [--list | <target>]\n"
            f"targets: {', '.join(TARGETS)}\n"
        )
        return 0
    if args[0] == "--list":
        for t in TARGETS:
            out.write(t + "\n")
        return 0

    target = args[0]
    if target not in TARGETS:
        err.write(f"error: unknown lint target {target!r} (valid: {', '.join(TARGETS)})\n")
        return 2

    repo_root = resolve_repo_root(cwd, env=eff_env)

    if target == "adr":
        return run_adr_lint(repo_root, stdout=out, stderr=err, env=eff_env)
    if target == "harness":
        return _run_harness(repo_root, out, err, eff_env)
    if target == "workflow-safety":
        return check_workflow_safety(repo_root, out, stderr=err, env=eff_env)
    if target == "moonbit":
        return _run_moonbit(repo_root, out, err, eff_env)
    if target == "repo":
        return _run_repo(repo_root, out, err, eff_env)

    results: list[tuple[str, str]] = []
    overall = 0
    for name, fn in (
        ("adr", lambda: run_adr_lint(repo_root, stdout=out, stderr=err, env=eff_env)),
        ("harness", lambda: _run_harness(repo_root, out, err, eff_env)),
        ("workflow-safety", lambda: check_workflow_safety(repo_root, out, stderr=err, env=eff_env)),
        ("moonbit", lambda: _run_moonbit(repo_root, out, err, eff_env)),
        ("hygiene", lambda: run_hygiene(["--repo-root", str(repo_root)], stdout=out, stderr=err, env=eff_env)),
    ):
        rc = fn()
        results.append((name, "PASS" if rc == 0 else "FAIL"))
        if rc != 0:
            overall = 1

    out.write("\n==> lint summary\n")
    for name, status in results:
        out.write(f"  {name:<18} {status}\n")
    return overall
