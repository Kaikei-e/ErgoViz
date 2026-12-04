---
trigger: always_on
---

# Agent Task Packet Rules

Rules for host-written task packets and delegated Antigravity workers.

- **Governing ADR on Line 1**: Any brief that edits production code must cite the governing ADR on line 1 (e.g., `Governing ADR: docs/ADR/NNNNNN.md (status: proposed)`). Workers inherit that ADR context and do not draft duplicate ADRs.
- **Required Packet Sections**: Every task packet is sized for a resumable turn (at most 15 minutes) and explicitly states:
  - `GOAL`: concrete objective of the task.
  - `SCOPE`: owned paths the worker may edit (disjoint across parallel workers) and read-only reference paths.
  - `CONSTRAINTS`: commands the worker may run, stated positively, along with any path or tooling limits.
  - `ACCEPTANCE`: deterministic verification commands that define completion.
  - `HANDOFF`: required closing report items.
- **Single Foreground Command per Call**: Execute one simple foreground command per shell call. Never use background execution (`&`, `nohup`), redirection (`>`, `>>`, `2>`, `<`), pipes (`|`), command chaining (`&&`, `||`, `;`), command substitution (`$(...)`, backticks), or `command -v` — headless `agy` denies them, and a single denial fails a batch task. Read and write files with file tools rather than the shell.
- **No Bulk Autofix**: Never run logic-mutating bulk autofix commands (such as `--fix`, `--unsafe-fixes`, or `--write --unsafe`). Fix targeted lint findings explicitly and re-verify with `./scripts/lint/run.sh <target>`.
- **Work-Bounded Scope (Not Time-Bounded)**: Bound work by owned paths and explicit acceptance commands, never by wall-clock time. Do not edit files outside owned paths, and stop to emit a handoff once owned work completes or hits a blocker.
- **Denial Reporting (No Workarounds)**: When a guard or sandbox denies a command or edit, stop trying workarounds. Report the exact denied action and the reason it was needed in the handoff.
- **No Recursive Delegation**: Workers execute directly inside their assigned workspace. Never invoke `agy-orch-mcp` or delegate back to the host.
- **Mandatory Handoff**: Every handoff must report:
  1. Files created or modified with the reason for each (confirming only owned paths were touched).
  2. Verification commands run and their exit codes.
  3. Behavior impact (state `"no behavior change"` explicitly when unchanged; never leave blank or use placeholders such as `TBD`, `N/A`, or `-`).
  4. Blockers, skipped checks, or denied commands with why they were needed.
