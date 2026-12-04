"""Agent harness self-check: verifies hooks, shared blocks, rules, skills, .gitignore, and rule ledger."""

from __future__ import annotations

import json
import os
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, TextIO

from .common import resolve_repo_root, run_cmd, split_frontmatter

MAX_CLAUDE_MD_LINES = 200
MAX_AGENTS_MD_BYTES = 24_000
HARNESS_REL = "scripts/harness/ergoviz-harness"
RULE_LEDGER_REL = ".agents/rules/rule-ledger.md"
AGY_TOP_KEY = "ergoviz-agent-harness"

VALID_HARNESS_SUBCOMMANDS: frozenset[str] = frozenset(
    {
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
    }
)

VALID_AGY_HOOK_SUBCOMMANDS: frozenset[str] = frozenset(
    {
        "session-start",
        "pre-shell",
        "pre-adr-read",
        "pre-edit",
        "post-edit",
        "stop",
    }
)

ALLOWED_LEDGER_TOOLCHAINS: frozenset[str] = frozenset(
    {"docdag", "moon", "python3", "zizmor", "actionlint"}
)

REQUIRED_SKILLS: frozenset[str] = frozenset(
    {
        "adr-preflight",
        "ergoviz-adr-writer",
        "plan-context-loader",
        "grill-with-docs",
        "reload",
        "tdd-workflow",
        "web-researcher",
        "security-auditor",
    }
)

BAD_ENV_VARS: tuple[str, ...] = ("CLAUDE_TOOL_INPUT", "CLAUDE_FILE_PATHS")
REPO_SCRIPT_REF_RE = re.compile(
    r"(?:\$CLAUDE_PROJECT_DIR|\$\{CLAUDE_PROJECT_DIR\}|\$\(git rev-parse --show-toplevel\))/([^\s'\";)]+)"
)
HARNESS_INVOCATION_RE = re.compile(
    r"scripts/harness/ergoviz-harness['\"]?(?:\s+([A-Za-z0-9_-]+)(?:\s+([A-Za-z0-9_-]+))?)?"
)
HARNESS_VAR_ASSIGN_RE = re.compile(
    r"\b([A-Za-z_][A-Za-z0-9_]*)=['\"]?[^\s'\";]*scripts/harness/ergoviz-harness['\"]?"
)
SHARED_MARKER_RE = re.compile(
    r"^\s*<!--\s*shared:([A-Za-z0-9_.-]+):(start|end)\s*-->\s*$"
)
MAX_JUDGMENT_RE = re.compile(r"^\s*max_judgment_rules\s*:\s*([+-]?\d+)\s*$")
HARNESS_CMD_RE = re.compile(
    r"(?:^|[\s`'\"(\[])(?:\./)?scripts/harness/ergoviz-harness(?:\s+([A-Za-z0-9_-]+))?"
)
BACKTICK_RE = re.compile(r"`([^`\n]+)`")
ADR_REF_RE = re.compile(r"(?:\[\[(\d{6})\]\]|\bADR-(\d{6})\b)")
SEP_ROW_RE = re.compile(r"^\|\s*:?-{2,}")

AGY_FLAT_EVENTS: frozenset[str] = frozenset(
    {"SessionStart", "Stop", "PreInvocation", "PostInvocation"}
)
AGY_GROUPED_EVENTS: frozenset[str] = frozenset({"PreToolUse", "PostToolUse"})
VALID_AGY_TRIGGERS: frozenset[str] = frozenset(
    {"always_on", "model_decision", "glob", "manual"}
)


@dataclass(frozen=True)
class SelfcheckFinding:
    code: str
    path: str
    message: str


def _parse_simple_frontmatter(fm_lines: list[str] | None) -> dict[str, Any]:
    """Parse flat YAML key/value and single-level list fields from frontmatter lines."""
    if not fm_lines:
        return {}
    result: dict[str, Any] = {}
    i = 0
    n = len(fm_lines)
    while i < n:
        line = fm_lines[i]
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            i += 1
            continue
        m = re.match(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$", line)
        if not m:
            i += 1
            continue
        key = m.group(1)
        val = m.group(2).strip()
        if val in ("|", ">", "|-", ">-"):
            buf: list[str] = []
            i += 1
            while i < n and (fm_lines[i].startswith((" ", "\t")) or not fm_lines[i].strip()):
                if fm_lines[i].strip():
                    buf.append(fm_lines[i].strip())
                i += 1
            result[key] = " ".join(buf)
            continue
        if val == "":
            items: list[str] = []
            j = i + 1
            while j < n:
                sub = fm_lines[j]
                if not sub.strip() or sub.strip().startswith("#"):
                    j += 1
                    continue
                lm = re.match(r"^\s+-\s+(.*)$", sub)
                if lm:
                    items.append(lm.group(1).strip().strip('"').strip("'"))
                    j += 1
                    continue
                if sub.startswith((" ", "\t")):
                    j += 1
                    continue
                break
            result[key] = items if items else ""
            i = j
            continue
        if val.startswith("[") and val.endswith("]"):
            inner = val[1:-1].strip()
            result[key] = (
                [x.strip().strip('"').strip("'") for x in inner.split(",") if x.strip()]
                if inner
                else []
            )
            i += 1
            continue
        result[key] = val.strip('"').strip("'")
        i += 1
    return result


def _load_json_file(
    path: Path,
    label: str,
    findings: list[SelfcheckFinding],
) -> dict[str, Any] | None:
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        findings.append(SelfcheckFinding("H1", label, f"failed to parse JSON: {exc}"))
        return None
    if not isinstance(raw, dict):
        findings.append(SelfcheckFinding("H1", label, "root JSON value must be an object"))
        return None
    return raw


def _check_harness_subcommands_in_cmd(
    label: str,
    cmd: str,
    findings: list[SelfcheckFinding],
) -> None:
    for m in HARNESS_INVOCATION_RE.finditer(cmd):
        sub = m.group(1)
        arg2 = m.group(2)
        if not sub:
            continue
        if sub not in VALID_HARNESS_SUBCOMMANDS:
            findings.append(
                SelfcheckFinding("H2", label, f"unknown harness subcommand {sub!r}")
            )
        elif sub == "agy-hook" and arg2 and arg2 not in VALID_AGY_HOOK_SUBCOMMANDS:
            findings.append(
                SelfcheckFinding("H2", label, f"unknown agy-hook subcommand {arg2!r}")
            )

    for vm in HARNESS_VAR_ASSIGN_RE.finditer(cmd):
        var = re.escape(vm.group(1))
        call_re = re.compile(
            rf"['\"]?\$(?:\{{{var}\}}|{var})['\"]?\s+([A-Za-z0-9_-]+)(?:\s+([A-Za-z0-9_-]+))?"
        )
        for cm in call_re.finditer(cmd):
            sub = cm.group(1)
            arg2 = cm.group(2)
            if sub not in VALID_HARNESS_SUBCOMMANDS:
                findings.append(
                    SelfcheckFinding("H2", label, f"unknown harness subcommand {sub!r}")
                )
            elif sub == "agy-hook" and arg2 and arg2 not in VALID_AGY_HOOK_SUBCOMMANDS:
                findings.append(
                    SelfcheckFinding("H2", label, f"unknown agy-hook subcommand {arg2!r}")
                )


def _check_command_refs(
    repo_root: Path,
    label: str,
    cmd: str,
    findings: list[SelfcheckFinding],
) -> None:
    for bad in BAD_ENV_VARS:
        if bad in cmd:
            findings.append(
                SelfcheckFinding("H2", label, f"uses unsupported legacy env var {bad}")
            )
    for m in REPO_SCRIPT_REF_RE.finditer(cmd):
        rel = m.group(1).rstrip(");")
        target = repo_root / rel
        if not target.is_file():
            findings.append(
                SelfcheckFinding("H2", label, f"referenced script does not exist: {rel}")
            )
        elif not os.access(target, os.X_OK):
            findings.append(
                SelfcheckFinding("H2", label, f"referenced script is not executable: {rel}")
            )
    _check_harness_subcommands_in_cmd(label, cmd, findings)


def _check_claude_or_codex_hooks(
    repo_root: Path,
    label: str,
    cfg: dict[str, Any],
    findings: list[SelfcheckFinding],
) -> int:
    hooks = cfg.get("hooks")
    if not isinstance(hooks, dict):
        findings.append(SelfcheckFinding("H1", label, "missing top-level `hooks` object"))
        return 0
    total = 0
    seen_commands: list[str] = []
    for event, entries in hooks.items():
        if not isinstance(entries, list):
            findings.append(SelfcheckFinding("H1", label, f"hooks.{event} must be a list"))
            continue
        for entry in entries:
            if not isinstance(entry, dict):
                findings.append(
                    SelfcheckFinding("H1", label, f"hooks.{event} item must be an object")
                )
                continue
            sub_hooks = entry.get("hooks")
            if not isinstance(sub_hooks, list):
                findings.append(
                    SelfcheckFinding("H1", label, f"hooks.{event} item missing `hooks` list")
                )
                continue
            for h in sub_hooks:
                if not isinstance(h, dict):
                    continue
                cmd = h.get("command")
                if not isinstance(cmd, str) or not cmd.strip():
                    findings.append(
                        SelfcheckFinding("H1", label, f"hooks.{event} handler missing command")
                    )
                    continue
                total += 1
                seen_commands.append(cmd)
                _check_command_refs(repo_root, label, cmd, findings)

    joined = "\n".join(seen_commands)
    required_tokens = (
        "preflight --hook",
        "selfcheck --hook",
        "guard-protected",
        "guard-exec",
        "guard-adr-read",
        "lint-changed --hook",
    )
    for token in required_tokens:
        if token not in joined:
            findings.append(
                SelfcheckFinding("H3", label, f"missing required hook command token: {token!r}")
            )
    return total


def _check_agy_hooks(
    repo_root: Path,
    label: str,
    cfg: dict[str, Any],
    findings: list[SelfcheckFinding],
) -> int:
    if "hooks" in cfg:
        findings.append(
            SelfcheckFinding(
                "H1",
                label,
                'Antigravity hooks.json must use named top-level hook keys, not a "hooks" wrapper',
            )
        )
        return 0
    keys = list(cfg.keys())
    if keys != [AGY_TOP_KEY]:
        findings.append(
            SelfcheckFinding(
                "H1",
                label,
                f"Antigravity hooks.json must have single top-level key {AGY_TOP_KEY!r}, got {keys!r}",
            )
        )
    total = 0
    seen_commands: list[str] = []
    for name, spec in sorted(cfg.items()):
        if not isinstance(spec, dict):
            findings.append(
                SelfcheckFinding("H1", label, f"top-level hook {name!r} must be an object")
            )
            continue
        if spec.get("enabled") is False:
            continue
        for event, entries in spec.items():
            if event == "enabled":
                continue
            if event in AGY_FLAT_EVENTS:
                if not isinstance(entries, list):
                    findings.append(
                        SelfcheckFinding("H1", label, f"{name}.{event} must be a flat list")
                    )
                    continue
                for h in entries:
                    if not isinstance(h, dict) or "hooks" in h:
                        findings.append(
                            SelfcheckFinding(
                                "H1", label, f"{name}.{event} must contain flat handler objects"
                            )
                        )
                        continue
                    cmd = h.get("command")
                    if not isinstance(cmd, str) or not cmd.strip():
                        findings.append(
                            SelfcheckFinding("H1", label, f"{name}.{event} missing command")
                        )
                        continue
                    total += 1
                    seen_commands.append(cmd)
                    _check_command_refs(repo_root, label, cmd, findings)
            elif event in AGY_GROUPED_EVENTS:
                if not isinstance(entries, list):
                    findings.append(
                        SelfcheckFinding("H1", label, f"{name}.{event} must be a grouped list")
                    )
                    continue
                for group in entries:
                    if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
                        findings.append(
                            SelfcheckFinding(
                                "H1", label, f"{name}.{event} items must have {{matcher, hooks}}"
                            )
                        )
                        continue
                    for h in group["hooks"]:
                        if not isinstance(h, dict):
                            continue
                        cmd = h.get("command")
                        if not isinstance(cmd, str) or not cmd.strip():
                            findings.append(
                                SelfcheckFinding("H1", label, f"{name}.{event} missing command")
                            )
                            continue
                        total += 1
                        seen_commands.append(cmd)
                        _check_command_refs(repo_root, label, cmd, findings)
            else:
                findings.append(
                    SelfcheckFinding("H1", label, f"unknown Antigravity hook event {event!r}")
                )

    joined = "\n".join(seen_commands)
    for sub in sorted(VALID_AGY_HOOK_SUBCOMMANDS):
        token = f"agy-hook {sub}"
        if token not in joined:
            findings.append(
                SelfcheckFinding("H3", label, f"missing required Antigravity hook: {token!r}")
            )
    return total


def _extract_shared_blocks(
    path: Path,
    label: str,
    findings: list[SelfcheckFinding],
) -> dict[str, str]:
    blocks: dict[str, str] = {}
    if not path.is_file():
        findings.append(SelfcheckFinding("H4", label, "file is missing"))
        return blocks
    current_name = ""
    buf: list[str] = []
    for idx, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        m = SHARED_MARKER_RE.match(line)
        if m:
            name, kind = m.group(1), m.group(2)
            if kind == "start":
                if current_name:
                    findings.append(
                        SelfcheckFinding("H4", f"{label}:{idx}", f"nested shared block {name!r}")
                    )
                if name in blocks:
                    findings.append(
                        SelfcheckFinding("H4", f"{label}:{idx}", f"duplicate shared block {name!r}")
                    )
                current_name = name
                buf = []
            else:
                if current_name != name:
                    findings.append(
                        SelfcheckFinding(
                            "H4", f"{label}:{idx}", f"mismatched shared end marker {name!r}"
                        )
                    )
                else:
                    blocks[name] = "\n".join(buf)
                current_name = ""
                buf = []
            continue
        if current_name:
            buf.append(line)
    if current_name:
        findings.append(SelfcheckFinding("H4", label, f"unclosed shared block {current_name!r}"))
    return blocks


def _glob_to_regex(pattern: str) -> re.Pattern[str]:
    pat = pattern.strip().removeprefix("./")
    parts: list[str] = ["^"]
    i = 0
    n = len(pat)
    while i < n:
        if pat.startswith("**/", i):
            parts.append("(?:.+/)?")
            i += 3
        elif pat.startswith("/**", i) and i + 3 == n:
            parts.append("/.+")
            i += 3
        elif pat.startswith("**", i):
            parts.append(".*")
            i += 2
        elif pat[i] == "*":
            parts.append("[^/]*")
            i += 1
        elif pat[i] == "?":
            parts.append("[^/]")
            i += 1
        else:
            parts.append(re.escape(pat[i]))
            i += 1
    parts.append("$")
    return re.compile("".join(parts))


def _check_rules_paths(
    repo_root: Path,
    tracked: list[str],
    findings: list[SelfcheckFinding],
) -> None:
    rules_dir = repo_root / ".claude" / "rules"
    if not rules_dir.is_dir():
        return
    candidates = set(tracked)
    for p in repo_root.rglob("*"):
        if ".git" in p.parts or "target" in p.parts or "node_modules" in p.parts:
            continue
        if p.is_file():
            candidates.add(p.relative_to(repo_root).as_posix())

    for md in sorted(rules_dir.rglob("*.md")):
        rel = md.relative_to(repo_root).as_posix()
        fm, _ = split_frontmatter(md.read_text(encoding="utf-8"))
        if not fm:
            continue
        in_paths = False
        patterns: list[str] = []
        for line in fm:
            if re.match(r"^paths\s*:", line):
                in_paths = True
                continue
            if in_paths:
                m = re.match(r"^\s*-\s+(.*)$", line)
                if m:
                    val = m.group(1).strip().strip('"').strip("'")
                    if val:
                        patterns.append(val)
                elif line.strip() and not line.strip().startswith("#"):
                    in_paths = False
        for pat in patterns:
            rx = _glob_to_regex(pat)
            if not any(rx.match(c) for c in candidates):
                findings.append(
                    SelfcheckFinding("H6", rel, f"paths glob {pat!r} matches no file in repo")
                )


def _check_agy_rules_frontmatter(
    repo_root: Path,
    findings: list[SelfcheckFinding],
) -> None:
    rules_dir = repo_root / ".agents" / "rules"
    if not rules_dir.is_dir():
        findings.append(SelfcheckFinding("H6", ".agents/rules", "directory missing"))
        return
    md_files = sorted(rules_dir.glob("*.md"))
    if not md_files:
        findings.append(SelfcheckFinding("H6", ".agents/rules", "no rule markdown files found"))
        return
    for md in md_files:
        rel = md.relative_to(repo_root).as_posix()
        fm, _ = split_frontmatter(md.read_text(encoding="utf-8"))
        if not fm:
            findings.append(SelfcheckFinding("H6", rel, "missing YAML frontmatter with `trigger`"))
            continue
        parsed = _parse_simple_frontmatter(fm)
        trigger = str(parsed.get("trigger") or "").strip()
        if trigger not in VALID_AGY_TRIGGERS:
            findings.append(
                SelfcheckFinding(
                    "H6",
                    rel,
                    f"invalid or missing `trigger` {trigger!r} (expected one of {sorted(VALID_AGY_TRIGGERS)})",
                )
            )
            continue
        if trigger == "model_decision":
            desc = parsed.get("description")
            if not isinstance(desc, str) or not desc.strip():
                findings.append(
                    SelfcheckFinding(
                        "H6", rel, "trigger `model_decision` requires non-empty `description`"
                    )
                )
        elif trigger == "glob":
            globs = parsed.get("globs")
            has_globs = (isinstance(globs, str) and bool(globs.strip())) or (
                isinstance(globs, list) and any(str(g).strip() for g in globs)
            )
            if not has_globs:
                findings.append(
                    SelfcheckFinding("H6", rel, "trigger `glob` requires non-empty `globs`")
                )


def _check_skills_parity(repo_root: Path, findings: list[SelfcheckFinding]) -> None:
    claude_skills = repo_root / ".claude" / "skills"
    agents_skills = repo_root / ".agents" / "skills"
    if not claude_skills.is_dir():
        findings.append(SelfcheckFinding("H7", ".claude/skills", "directory missing"))
        return
    if not agents_skills.is_dir():
        findings.append(SelfcheckFinding("H7", ".agents/skills", "directory missing"))
        return

    c_names = {
        d.name for d in claude_skills.iterdir() if d.is_dir() and (d / "SKILL.md").is_file()
    }
    a_names = {
        d.name for d in agents_skills.iterdir() if d.is_dir() and (d / "SKILL.md").is_file()
    }
    for req in sorted(REQUIRED_SKILLS):
        if req not in c_names:
            findings.append(
                SelfcheckFinding("H7", f".claude/skills/{req}", "required skill missing")
            )
        if req not in a_names:
            findings.append(
                SelfcheckFinding("H7", f".agents/skills/{req}", "required skill missing")
            )
    for missing in sorted(c_names - a_names):
        findings.append(
            SelfcheckFinding(
                "H7",
                f".agents/skills/{missing}",
                "skill exists in .claude/skills but missing in .agents/skills",
            )
        )
    for extra in sorted(a_names - c_names):
        findings.append(
            SelfcheckFinding(
                "H7",
                f".claude/skills/{extra}",
                "skill exists in .agents/skills but missing in .claude/skills",
            )
        )
    for name in sorted(c_names & a_names):
        c_dir = claude_skills / name
        a_dir = agents_skills / name
        c_files = {p.relative_to(c_dir).as_posix() for p in c_dir.rglob("*") if p.is_file()}
        a_files = {p.relative_to(a_dir).as_posix() for p in a_dir.rglob("*") if p.is_file()}
        for rel_f in sorted(c_files - a_files):
            findings.append(
                SelfcheckFinding(
                    "H7",
                    f".agents/skills/{name}/{rel_f}",
                    "file exists in .claude/skills copy but missing in .agents/skills copy",
                )
            )
        for rel_f in sorted(a_files - c_files):
            findings.append(
                SelfcheckFinding(
                    "H7",
                    f".claude/skills/{name}/{rel_f}",
                    "file exists in .agents/skills copy but missing in .claude/skills copy",
                )
            )
        for rel_f in sorted(c_files & a_files):
            if (c_dir / rel_f).read_bytes() != (a_dir / rel_f).read_bytes():
                findings.append(
                    SelfcheckFinding(
                        "H7",
                        f".agents/skills/{name}/{rel_f}",
                        "file drifted from .claude/skills copy",
                    )
                )

        fm, _ = split_frontmatter((c_dir / "SKILL.md").read_text(encoding="utf-8"))
        parsed = _parse_simple_frontmatter(fm)
        skill_name = str(parsed.get("name") or "").strip()
        if skill_name != name:
            findings.append(
                SelfcheckFinding(
                    "H7",
                    f".claude/skills/{name}/SKILL.md",
                    f"SKILL.md frontmatter name {skill_name!r} does not match directory {name!r}",
                )
            )


def _check_rule_ledger(repo_root: Path, findings: list[SelfcheckFinding]) -> None:
    ledger_path = repo_root / RULE_LEDGER_REL
    if not ledger_path.is_file():
        findings.append(SelfcheckFinding("H8", RULE_LEDGER_REL, "rule ledger file is missing"))
        return
    text = ledger_path.read_text(encoding="utf-8")
    fm, body = split_frontmatter(text)
    parsed_fm = _parse_simple_frontmatter(fm)
    if str(parsed_fm.get("trigger") or "").strip() != "model_decision":
        findings.append(
            SelfcheckFinding(
                "H8",
                RULE_LEDGER_REL,
                "rule ledger frontmatter must declare `trigger: model_decision`",
            )
        )
    desc = parsed_fm.get("description")
    if not isinstance(desc, str) or not desc.strip():
        findings.append(
            SelfcheckFinding(
                "H8",
                RULE_LEDGER_REL,
                "rule ledger frontmatter must declare non-empty `description`",
            )
        )
    max_judgment: int | None = None
    if fm:
        for line in fm:
            m = MAX_JUDGMENT_RE.match(line)
            if m:
                max_judgment = int(m.group(1))
                break
    if max_judgment is None or max_judgment < 0:
        findings.append(
            SelfcheckFinding(
                "H8",
                RULE_LEDGER_REL,
                "frontmatter must declare non-negative integer `max_judgment_rules`",
            )
        )
        return

    adr_ids: set[str] = set()
    adr_dir = repo_root / "docs" / "ADR"
    if adr_dir.is_dir():
        for p in adr_dir.iterdir():
            m = re.match(r"^(\d{6})\.md$", p.name)
            if m:
                adr_ids.add(m.group(1))

    header_found = False
    judgment_count = 0
    row_count = 0
    for line_no, line in enumerate(body.splitlines(), start=1):
        s = line.strip()
        if not s.startswith("|"):
            continue
        if SEP_ROW_RE.match(s):
            continue
        cols = [
            c.replace(r"\|", "|").strip()
            for c in re.split(r"(?<!\\)\|", s.strip("|"))
        ]
        if not header_found:
            if cols != ["ID", "規則", "強制手段", "由来"]:
                findings.append(
                    SelfcheckFinding("H8", RULE_LEDGER_REL, f"unexpected table headers: {cols}")
                )
            header_found = True
            continue
        if len(cols) != 4:
            findings.append(
                SelfcheckFinding(
                    "H8", f"{RULE_LEDGER_REL}:{line_no}", f"expected 4 columns, got {len(cols)}"
                )
            )
            continue
        row_count += 1
        row_id, _rule, enforcement, origin = cols

        for m in ADR_REF_RE.finditer(origin):
            ref_id = m.group(1) or m.group(2)
            if ref_id and ref_id not in adr_ids:
                findings.append(
                    SelfcheckFinding(
                        "H8", RULE_LEDGER_REL, f"{row_id}: unknown ADR reference {ref_id}"
                    )
                )

        if enforcement.startswith("判断"):
            judgment_count += 1
            continue

        valid_ref = False
        harness_exists = (repo_root / HARNESS_REL).is_file()
        for m in HARNESS_CMD_RE.finditer(enforcement):
            sub = m.group(1)
            if sub and sub in VALID_HARNESS_SUBCOMMANDS:
                if harness_exists:
                    valid_ref = True
                else:
                    findings.append(
                        SelfcheckFinding(
                            "H8", RULE_LEDGER_REL, f"{row_id}: {HARNESS_REL} does not exist"
                        )
                    )
            elif sub:
                findings.append(
                    SelfcheckFinding(
                        "H8", RULE_LEDGER_REL, f"{row_id}: unknown harness subcommand {sub!r}"
                    )
                )
        for bt in BACKTICK_RE.findall(enforcement):
            parts = bt.strip().split()
            if not parts:
                continue
            token = parts[0]
            if token.startswith("./"):
                token = token[2:]
            if token == HARNESS_REL:
                if len(parts) >= 2 and parts[1] in VALID_HARNESS_SUBCOMMANDS and harness_exists:
                    valid_ref = True
            elif "/" in token:
                if (repo_root / token).exists():
                    valid_ref = True
                else:
                    findings.append(
                        SelfcheckFinding(
                            "H8", RULE_LEDGER_REL, f"{row_id}: referenced script missing: {token}"
                        )
                    )
            elif token in ALLOWED_LEDGER_TOOLCHAINS:
                valid_ref = True
        if not valid_ref:
            findings.append(
                SelfcheckFinding(
                    "H8",
                    RULE_LEDGER_REL,
                    f"{row_id}: non-judgment rule must cite an existing harness/lint script or allowed toolchain command",
                )
            )

    if row_count == 0:
        findings.append(SelfcheckFinding("H8", RULE_LEDGER_REL, "rule ledger has no rows"))
    if judgment_count != max_judgment:
        findings.append(
            SelfcheckFinding(
                "H8",
                RULE_LEDGER_REL,
                f"judgment rule count ({judgment_count}) != max_judgment_rules ({max_judgment}); "
                "ratchet max_judgment_rules down when mechanizing a rule, and never add new judgment rules without approval",
            )
        )


def _check_gitignore(
    repo_root: Path,
    env: dict[str, str],
    findings: list[SelfcheckFinding],
) -> None:
    gi_path = repo_root / ".gitignore"
    if not gi_path.is_file():
        findings.append(SelfcheckFinding("H9", ".gitignore", "file is missing"))
        return

    wt = run_cmd(
        ["git", "-C", str(repo_root), "rev-parse", "--is-inside-work-tree"],
        env=env,
    )
    if wt.returncode == 0 and wt.stdout.strip() == "true":
        for probe, label in (("docs/internal/", "docs/internal/"), (".mcp.json", "/.mcp.json")):
            res = run_cmd(
                ["git", "-C", str(repo_root), "check-ignore", "-q", "--", probe],
                env=env,
            )
            if res.returncode != 0:
                findings.append(
                    SelfcheckFinding("H9", ".gitignore", f".gitignore must ignore `{label}`")
                )
        return

    entries = {
        line.strip()
        for line in gi_path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.strip().startswith("#")
    }
    if not (entries & {"docs/internal/", "docs/internal", "/docs/internal/", "/docs/internal"}):
        findings.append(
            SelfcheckFinding("H9", ".gitignore", ".gitignore must ignore `docs/internal/`")
        )
    if not (entries & {"/.mcp.json", ".mcp.json"}):
        findings.append(
            SelfcheckFinding("H9", ".gitignore", ".gitignore must ignore `/.mcp.json`")
        )


def run_selfcheck(
    repo_root: Path,
    *,
    env: dict[str, str] | None = None,
) -> tuple[list[SelfcheckFinding], dict[str, Any]]:
    eff_env = dict(os.environ) if env is None else dict(env)
    findings: list[SelfcheckFinding] = []

    tracked_res = run_cmd(["git", "-C", str(repo_root), "ls-files", "-z"], env=eff_env)
    tracked = (
        [x for x in tracked_res.stdout.split("\x00") if x] if tracked_res.returncode == 0 else []
    )

    entry = repo_root / HARNESS_REL
    if not entry.is_file():
        findings.append(SelfcheckFinding("H0", HARNESS_REL, "harness entry script is missing"))
    elif not os.access(entry, os.X_OK):
        findings.append(SelfcheckFinding("H0", HARNESS_REL, "harness entry script is not executable"))

    claude_path = repo_root / ".claude" / "settings.json"
    codex_path = repo_root / ".codex" / "hooks.json"
    agy_path = repo_root / ".agents" / "hooks.json"

    claude_hooks = 0
    if claude_path.is_file():
        cfg = _load_json_file(claude_path, ".claude/settings.json", findings)
        if cfg is not None:
            claude_hooks = _check_claude_or_codex_hooks(
                repo_root, ".claude/settings.json", cfg, findings
            )
    else:
        findings.append(SelfcheckFinding("H1", ".claude/settings.json", "file is missing"))

    codex_hooks = 0
    if codex_path.is_file():
        cfg = _load_json_file(codex_path, ".codex/hooks.json", findings)
        if cfg is not None:
            codex_hooks = _check_claude_or_codex_hooks(
                repo_root, ".codex/hooks.json", cfg, findings
            )
    else:
        findings.append(SelfcheckFinding("H1", ".codex/hooks.json", "file is missing"))

    agy_hooks = 0
    if agy_path.is_file():
        cfg = _load_json_file(agy_path, ".agents/hooks.json", findings)
        if cfg is not None:
            agy_hooks = _check_agy_hooks(repo_root, ".agents/hooks.json", cfg, findings)
    else:
        findings.append(SelfcheckFinding("H1", ".agents/hooks.json", "file is missing"))

    claude_blocks = _extract_shared_blocks(repo_root / "CLAUDE.md", "CLAUDE.md", findings)
    agents_blocks = _extract_shared_blocks(repo_root / "AGENTS.md", "AGENTS.md", findings)
    all_keys = sorted(set(claude_blocks) | set(agents_blocks))
    if "critical-rules" not in claude_blocks:
        findings.append(
            SelfcheckFinding("H4", "CLAUDE.md", "missing required shared block 'critical-rules'")
        )
    if "critical-rules" not in agents_blocks:
        findings.append(
            SelfcheckFinding("H4", "AGENTS.md", "missing required shared block 'critical-rules'")
        )
    for key in all_keys:
        if key not in claude_blocks:
            findings.append(SelfcheckFinding("H4", "CLAUDE.md", f"missing shared block {key!r}"))
        elif key not in agents_blocks:
            findings.append(SelfcheckFinding("H4", "AGENTS.md", f"missing shared block {key!r}"))
        elif claude_blocks[key] != agents_blocks[key]:
            findings.append(
                SelfcheckFinding("H4", "AGENTS.md", f"shared block {key!r} differs from CLAUDE.md")
            )

    claude_md = repo_root / "CLAUDE.md"
    if claude_md.is_file():
        line_count = len(claude_md.read_text(encoding="utf-8").splitlines())
        if line_count > MAX_CLAUDE_MD_LINES:
            findings.append(
                SelfcheckFinding(
                    "H5", "CLAUDE.md", f"{line_count} lines exceeds budget of {MAX_CLAUDE_MD_LINES}"
                )
            )
    agents_md = repo_root / "AGENTS.md"
    if agents_md.is_file():
        byte_size = agents_md.stat().st_size
        if byte_size > MAX_AGENTS_MD_BYTES:
            findings.append(
                SelfcheckFinding(
                    "H5",
                    "AGENTS.md",
                    f"{byte_size} bytes exceeds Antigravity cap of {MAX_AGENTS_MD_BYTES}",
                )
            )

    _check_rules_paths(repo_root, tracked, findings)
    _check_agy_rules_frontmatter(repo_root, findings)
    _check_skills_parity(repo_root, findings)
    _check_rule_ledger(repo_root, findings)
    _check_gitignore(repo_root, eff_env, findings)

    meta = {
        "claude_hooks": claude_hooks,
        "codex_hooks": codex_hooks,
        "agy_hooks": agy_hooks,
        "shared_blocks": len(all_keys),
    }
    return findings, meta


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

    root_arg = ""
    hook = False
    i = 0
    while i < len(args):
        arg = args[i]
        if arg in ("-h", "--help"):
            out.write("usage: ergoviz-harness selfcheck [--root DIR] [--hook]\n")
            return 0
        if arg == "--hook":
            hook = True
            i += 1
        elif arg == "--root" and i + 1 < len(args):
            root_arg = args[i + 1]
            i += 2
        else:
            err.write(f"error: unknown argument {arg!r}\n")
            return 2

    repo_root = Path(root_arg).resolve() if root_arg else resolve_repo_root(cwd, env=env)
    findings, meta = run_selfcheck(repo_root, env=env)

    if hook:
        if findings:
            codes = ", ".join(sorted({f.code for f in findings}))
            out.write(
                f"agent_harness_selfcheck_FAILED: {len(findings)} finding(s) ({codes}); run ./scripts/harness/ergoviz-harness selfcheck\n"
            )
        else:
            out.write(
                f"agent_harness_selfcheck: OK (claude_hooks={meta['claude_hooks']}, codex_hooks={meta['codex_hooks']}, agy_hooks={meta['agy_hooks']}, shared_blocks={meta['shared_blocks']})\n"
            )
        return 0

    if findings:
        for f in findings:
            out.write(f"{f.code} {f.path}: {f.message}\n")
        return 1
    out.write(
        f"agent_harness_selfcheck: OK (claude_hooks={meta['claude_hooks']}, codex_hooks={meta['codex_hooks']}, agy_hooks={meta['agy_hooks']}, shared_blocks={meta['shared_blocks']})\n"
    )
    return 0
