# AGENTS Playbook — ErgoViz

Guardrails for AI coding agents working in this repository — including delegated workers
(Antigravity CLI via `agy-orch-mcp`, Codex) that do not load `CLAUDE.md` automatically.
Root `CLAUDE.md` stays the canonical project context; shared critical rules below are
verified byte-for-byte against `CLAUDE.md` by `./scripts/harness/ergoviz-harness selfcheck`.

## Mission & Scope

- ErgoViz is a deterministic Zero-JS single-ADR compiler for DocDag implemented in MoonBit (`moon` toolchain, `--target wasm`) with root `moon.mod`, compiler packages under `src/`, and JS/Wasmtime hosts under `hosts/`. (MoonBit-specific harness checks activate whenever `moon.mod` or `moon.mod.json` exists at the repository root.)
- Design decisions and architectural contracts are recorded as ADRs under `docs/ADR/` and queried via `docdag`.
- Mechanical guardrails are enforced consistently across Claude Code (`.claude/settings.json`), Antigravity (`.agents/hooks.json`), and Codex (`.codex/hooks.json`) via `scripts/harness/ergoviz-harness` and DocDag (`docdag.yaml`, `[[000001]]`).
- `docs/internal/` is a private, gitignored location. Never copy, quote, or summarize its contents into tracked files, commit messages, or pull requests.

## Baseline Workflow for Agents

1. **Confirm context** — Read this playbook, `.agents/rules/task-packet.md`, and binding ADRs via `docdag` (`docdag prime`, `docdag query --binding --fields id,title,status,path`, `docdag context <id> --depth 2 --budget 1500`). Never read `docs/ADR/` directly with shell commands.
2. **Plan & draft ADR** — Before editing production files, run `./scripts/harness/ergoviz-harness preflight <paths>`. Allocate the next 6-digit ID with `docdag new "<title>" --dry-run --format json`, draft `docs/ADR/NNNNNN.md` (`status: proposed`) from `docs/ADR/template.md`, and check it with `docdag validate --touching <path>` (exempt paths are listed below).
3. **Implement test-first (TDD)** — Write failing tests first (RED), implement the minimal code to pass (GREEN), then refactor. Keep code, code comments, docstrings, commit messages, and UI text in English, with no issue numbers or phase labels.
4. **Verify & finalize ADR** — Run `./scripts/lint/run.sh repo`, `python3 -m pytest -q tests`, and (when `moon.mod` or `moon.mod.json` exists) `moon fmt` → `moon check` → `moon test`. When ADR files or `docdag.yaml` changed, also run `docdag validate --immutable-since origin/main` and `docdag lint --strict`. After tests pass, promote the drafted ADR (`proposed` → `accepted`) and rerun `./scripts/lint/run.sh adr`.
5. **Communicate** — Follow the Handoff Checklist below. Never push or create pull requests autonomously.

## Repository Map

- `moon.mod` — Root MoonBit module manifest (`source = "src"`, `preferred_target = "wasm"`, zero external dependencies).
- `src/` — MoonBit compiler packages (`moon.pkg`, `*.mbt`) implementing YAML/Markdown parsing, validation, SHA-256 CSP, layout, HTML/SVG rendering, and the WASM ABI.
- `hosts/` — Dual-host WASM wrappers (`hosts/js/` ESM/CLI and `hosts/wasmtime/` WASI runner).
- `docs/ADR/` — Architecture Decision Records (`NNNNNN.md`, 6-digit zero-padded IDs, template `docs/ADR/template.md`, starting with `000001.md`). Managed by DocDag; always inspect via `docdag`.
- `docs/internal/` — Private, gitignored location. Never copy, quote, or summarize anything from it into tracked files, commit messages, or PRs.
- `docdag.yaml` — Root DocDag v0.9 configuration defining ADR frontmatter (`title`, `date`, `status`, `tags`, `affected_components` in `compiler | harness | docs | ci | tooling | repo-wide`, optional `depends-on` / `supersedes`) and required H2 sections (`Status`, `Context`, `Decision`, `Consequences`).
- `scripts/harness/` — Stdlib-only Python 3 agent harness package and CLI entry point `scripts/harness/ergoviz-harness`.
- `scripts/lint/` — Canonical lint runner `scripts/lint/run.sh`, delegating to `ergoviz-harness lint`.
- `tests/` — Pytest suite validating the agent harness (`tests/test_harness.py`) and dual-host WASM compiler behavior (`tests/test_wasm_dual_host.py`).
- `.claude/` — Claude Code hooks (`settings.json`), rules (`rules/ci-workflows.md`), and skills (`skills/<name>/`).
- `.agents/` — Antigravity hooks (`hooks.json`, top-level key `ergoviz-agent-harness`), rules (`rules/rule-ledger.md`, `rules/task-packet.md`), and skills (`skills/<name>/`, kept byte-identical with `.claude/skills/`).
- `.codex/` — Codex hooks (`hooks.json`).
- `.github/workflows/` — CI workflows checked by `workflow-safety` (`zizmor`, `actionlint`, and `.claude/rules/ci-workflows.md`).
- Root files — `CLAUDE.md`, `AGENTS.md`, `README.md`, `LICENSE`, `.gitignore` (keeps `docs/internal/` and `/.mcp.json` ignored), and `moon.mod`.

## Commands

Run **one simple command per shell call** from the repository root — do not chain commands with `cd ... &&`.

DocDag, harness, lint, and test commands:

```bash
docdag prime
docdag query --binding --fields id,title,status,path
docdag context <id> --depth 2 --budget 1500
docdag new "<title>" --dry-run --format json
docdag validate --touching <path>
docdag validate --immutable-since origin/main
docdag lint --strict
./scripts/harness/ergoviz-harness preflight <paths>
./scripts/harness/ergoviz-harness selfcheck
./scripts/harness/ergoviz-harness hygiene
./scripts/lint/run.sh --list
./scripts/lint/run.sh <target>
python3 -m pytest -q tests
```

- `./scripts/lint/run.sh <target>` accepts `adr | harness | workflow-safety | moonbit | repo | all` (plus `--list`). `repo` runs `adr`, `harness`, `workflow-safety`, `moonbit`, and `hygiene`. `moonbit` runs `moon fmt --check`, `moon check`, and `moon test` whenever `moon.mod` or `moon.mod.json` exists (silent no-op otherwise).
- Run MoonBit verification in order, one command per call:

```bash
moon fmt
moon check
moon test
```

## Critical Rules

These rules are synchronized byte-for-byte with root `CLAUDE.md`; `./scripts/harness/ergoviz-harness selfcheck` fails if the two copies diverge.

<!-- shared:critical-rules:start -->
1. **IMPORTANT: ADR First** — 本番コード編集前に `docdag query --binding` で binding ADR を確認し、`docdag new "<title>" --dry-run --format json` で採番した `docs/ADR/NNNNNN.md`（`status: proposed`）を `docs/ADR/template.md` から起票して `docdag validate --touching` で検証してから編集し、テスト通過後に `accepted` へ昇格する（`docs/**`・`docdag.yaml`・`*.md`・テストは免除、`ergoviz-harness preflight` が強制、[[000001]]）。
2. **IMPORTANT: TDD First** — 失敗するテストを先に書く（RED → GREEN → REFACTOR）。RED と GREEN は別コミットにし、それ以外はステップごとにコミットせず全ステップ完了後にまとめる。
3. **IMPORTANT: 完了前に検証** — `moon.mod` または `moon.mod.json` がある場合は `moon fmt` → `moon check` → `moon test` を通す。常に `./scripts/lint/run.sh repo` を通し、ADR・`docdag.yaml` を触れたら `docdag validate --immutable-since origin/main` と `docdag lint --strict` も通す。
4. **IMPORTANT: ADR は docdag で読む・確定 ADR は追記専用** — `docs/ADR/` を cat / grep / sed で読まず `docdag prime`・`docdag context <id>`・`docdag query` を使う（`ergoviz-harness guard-adr-read`）。確定済み ADR の本文は書き換えず、置換は新しい ADR の `supersedes:` で行う（`ergoviz-harness adr-gate`）。
5. **IMPORTANT: `docs/internal/` は非公開** — gitignore 済みの非公開ドラフト置き場。文脈として読むのはよいが、内容を追跡ファイル・コミットメッセージ・PR に写さない。根拠として引用が必要なら先に ADR へ昇格させる（`ergoviz-harness hygiene`）。
6. **No push / リモート変更禁止** — `git push`・`gh pr create`・`gh pr merge`・`gh workflow run`・`gh run rerun|cancel` などのリモート変更と `--no-verify` は実行せず、ユーザに委ねる（`ergoviz-harness guard-exec`）。
7. **Protect secrets** — `.git/**`・`.env*`・`*.key`・`*.pem`・`secrets/` は直接編集しない（`ergoviz-harness guard-protected`）。
8. **依存追加は承認制** — MoonBit パッケージ（mooncakes）やハーネスへの外部依存の追加は先にユーザ承認を得る。ハーネスは Python 3 標準ライブラリだけで書く。
9. **English in code** — コードコメント・docstring・コミットメッセージ・UI テキストは英語。Issue 番号や "Phase N" をコード・コメントに書かない。
<!-- shared:critical-rules:end -->

## ADR Preflight and Rule Ledger

- **ADR Preflight**: Workflow, exemptions, and hook wiring live in `.agents/skills/adr-preflight/SKILL.md` (mirrored identically in `.claude/skills/adr-preflight/SKILL.md`). `ergoviz-harness preflight` blocks production edits across Claude Code, Antigravity, and Codex until `docdag validate` passes and a valid new or modified `docs/ADR/NNNNNN.md` exists in the working change (staged, unstaged, or untracked).
- **Preflight Exemptions**: `docs/**`, `docdag.yaml`, any `*.md`, `LICENSE`, `.gitignore`, `.worktreeinclude`, and test paths (`tests/**`, `testdata/**`, `fixtures/**`, `**/*_test.mbt`, `**/*_wbtest.mbt`, `**/__snapshot__/**`). Everything else (`scripts/**`, `.claude/**`, `.agents/**`, `.codex/**`, `.github/**`, `src/**`, `hosts/**`, `*.mbt`, `moon.mod`, `moon.mod.json`, `moon.pkg`, `moon.pkg.json`) requires an ADR, with MoonBit module/package files, `src/**`, and `hosts/**` mapping to the `compiler` component. Emergency kill switch: `ERGOVIZ_ADR_PREFLIGHT=disabled`.
- **ADR Reading & Immutability**: `guard-adr-read` blocks raw shell reads or searches (`cat`, `head`, `tail`, `less`, `sed -n`, `awk`, `grep`, `rg`, `find`, `ls`) targeting `docs/ADR/` and points to `docdag`. `adr-gate` enforces append-only immutability on accepted ADRs; replace an existing decision via `supersedes:` in a new ADR.
- **Protected Paths & Exec Guard**: `guard-protected` denies edits to `.git/**`, `.env`, `.env.*`, `*.env` (except `.env.example`, `.env.template`, `.env.sample`), `*.pem`, `*.key`, and `**/secrets/**` (case-insensitively). `guard-exec` denies remote mutations, `--no-verify` / `--no-gpg-sign`, and backgrounded verification commands (`&`, `nohup`), including wrapped shells (`sh -c`, `bash -c`, `env`, `xargs`, `timeout`, `nohup`, `nice`).
- **Worktree Hygiene**: `ergoviz-harness hygiene` rejects 0-byte truncations of tracked files, unallowlisted 0-byte untracked/staged files, tracked or unignored `docs/internal/`, and stray native (ELF/Mach-O/PE) or WebAssembly (`\x00asm`) binaries (tracked, untracked, or staged) outside `.gitignore` build directories and `scripts/lint/empty_file_allowlist.toml` (`[untracked_empty]`, `[wasm_binary]`).
- **Rule Ledger**: Every rule is paired with its mechanical check (or marked `判断（...）`) in `.agents/rules/rule-ledger.md`. `./scripts/harness/ergoviz-harness selfcheck` verifies every cited command (`scripts/harness/ergoviz-harness <subcommand>`, `scripts/lint/run.sh`, or toolchain commands `docdag`, `moon`, `python3`, `zizmor`, `actionlint`), enforces `.claude/skills/` ↔ `.agents/skills/` byte parity, checks `.agents/rules/*.md` `trigger` frontmatter, and enforces the monotonic `max_judgment_rules` ratchet.

## Git & Delegation Policy

- **Host orchestrator** (Claude Code, Codex): decomposes work into `.agents/rules/task-packet.md` packets (`GOAL`, `SCOPE`, `CONSTRAINTS`, `ACCEPTANCE`, `HANDOFF`; governing ADR on line 1; sized for a resumable turn of at most 15 minutes). Dispatches investigation and web research via parallel `antigravity_run` calls (`mode: "plan"`, `autonomy: "safe"`), disjoint multi-file edits via `antigravity_batch` on a clean tree with argv verification gates followed by `antigravity_fetch` and host-side `git apply` of `final.patch`, and small single-scope edits via `antigravity_run` (`mode: "accept-edits"`). Reviews `verified_outputs` and `git diff` rather than worker prose, and reruns verification on the host.
- **Worker** (Antigravity CLI): investigates, edits, and tests directly inside the assigned workspace. **No recursive delegation** — never invoke `agy-orch-mcp` or delegate back to the host. `agy acp` workers load `.agents/` hooks, rules, and skills, so ADR preflight gates worker edits too. When a guard denies a command or edit, do not look for a workaround; report the denial and why the action was needed.
- **No remote mutations**: Never run `git push`, `git remote add|set-url|update`, `git fetch` with push refspecs, `gh pr create`, `gh pr merge`, `gh workflow run`, `gh run rerun`, `gh run cancel`, `gh repo sync`, or `gh release create|upload`. Never pass `--no-verify` or `--no-gpg-sign`. Report that changes are ready instead.
- **Commit policy**: Commit only when explicitly asked. Do not commit per step; bundle all steps at completion, with one exception — TDD work puts failing tests (RED) and the passing implementation (GREEN) in two separate commits.

## Handoff Checklist

- Files created or modified, with the reason for each (confirming only owned paths were touched).
- Commands run and their results — `./scripts/lint/run.sh repo`, `python3 -m pytest -q tests`, `./scripts/harness/ergoviz-harness selfcheck`, `./scripts/harness/ergoviz-harness hygiene`, `docdag validate --immutable-since origin/main` and `docdag lint --strict` (when ADR or `docdag.yaml` files changed), and `moon fmt` / `moon check` / `moon test` (when `moon.mod` or `moon.mod.json` exists).
- Drafted ADR promoted to `status: accepted` after tests pass (when production files changed).
- Anything skipped, blocked, denied by a guard, or left undecided, stated plainly.
