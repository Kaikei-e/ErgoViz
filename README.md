<h1 align="center">ErgoViz</h1>

<p align="center">
  Deterministic, Zero-JS single-ADR compiler for <a href="https://github.com/Kaikei-e/DocDag">DocDag</a>, written in <a href="https://www.moonbitlang.com/">MoonBit</a> (<code>--target wasm</code>).<br />
  Compiles one Markdown ADR into a self-contained HTML5 document with identical bytes across browsers, Node.js, and Wasmtime.
</p>

<p align="center">
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/adr-graph.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/adr-graph.yml/badge.svg" alt="ADR supersedes graph" /></a>
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/harness-lint.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/harness-lint.yml/badge.svg" alt="Agent harness &amp; boundary lint" /></a>
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/moonbit-compiler.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/moonbit-compiler.yml/badge.svg" alt="MoonBit compiler &amp; dual-host verification" /></a>
</p>

<p align="center"><img src="docs/images/readme/hero.webp" alt="A proposed ADR compiled by ErgoViz, on desktop and on a phone: status and title in the center, ADRs it builds on to the left, reopen conditions and unknowns to the right" width="100%" /></p>

<p align="center"><a href="#what-ergoviz-does">What ErgoViz does</a> · <a href="#screens">Screens</a> · <a href="#quick-start">Quick start</a> · <a href="#input-format">Input format</a> · <a href="#output--wasm-abi">Output &amp; WASM ABI</a> · <a href="#repository-map">Repository map</a> · <a href="#development">Development</a> · <a href="#adrs">ADRs</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="RELEASING.md">Releasing</a></p>

## What ErgoViz does

ErgoViz is a pure two-stage compiler (`compile(source, options) -> Result[String, Array[Diagnostic]]`): Layer 1 (`parse_and_validate`) checks one ADR against a strict schema, and Layer 2 (`render_html`) emits a single offline HTML5 file with inline CSS, inline integer-coordinate SVGs, and zero external dependencies (`moonbitlang/core` only; hosts and repo scripts use stdlib only).

**What it does not do:**
- No cross-document graph checks (`depends-on`, `supersedes`, cycle detection, immutability). Run `docdag validate` for corpus integrity.
- No LLM summarization, prose rewriting, or heuristic extraction. Every header entry, slot, table, and diagram maps directly from explicit document syntax.
- No runtime JavaScript, no `<form>` elements, no network calls, and no inline `style="..."` attributes in emitted HTML or SVG.

**Two-Plane validation:**
- **Plane 1 (Structural Integrity, fail-closed):** Missing or invalid YAML frontmatter, invalid calendar dates, missing or out-of-order required headings, malformed `ev-*` blocks, unknown `verdict` keys, mismatched comparison columns, unclosed fences, or invalid `[[NNNNNN]]` references abort compilation and return sorted JSON diagnostics with no HTML output.
- **Plane 2 (Epistemic Uncertainty, fail-open):** Explicit `Unknowns` entries and `?` rating cells are kept as first-class data rather than errors, accompanied by two non-blocking audit signals computed from `ev-compare`:
  1. Flags `verdict` cells rated `低`/`low`, `?`, or lower than another option.
  2. Flags when `verdict` is rated `高`/`high` on every criterion while `Cons / Tradeoffs` has no meaningful entries.

## Screens

Every screenshot below is real Zero-JS HTML compiled by `wasm_abi.wasm` from the synthetic fixture in [`fixtures/readme-sample-adr.md`](fixtures/readme-sample-adr.md). The status comparison changes only the fixture's `status` value.

<table>
  <tr><td width="50%" align="center"><img src="docs/images/readme/status-desktop.webp" alt="The same ADR header as accepted, on solid forest green, and as superseded, on a pale surface with the title struck through" width="100%" /><br /><sub><b>Status</b> · whether the decision is in force shows in the word, the surface, and the title</sub></td><td width="50%" align="center"><img src="docs/images/readme/decision-desktop.webp" alt="Decision section with a five-stage rollout track and a module tree" width="100%" /><br /><sub><b>Decision</b> · <code>ev-flow</code> stages by reversibility and an <code>ev-tree</code> diagram</sub></td></tr>
  <tr><td width="50%" align="center"><img src="docs/images/readme/alternatives-desktop.webp" alt="Alternatives section with a comparison table and the reasons for each option" width="100%" /><br /><sub><b>Alternatives</b> · <code>ev-compare</code> ratings, then each option beside its reason</sub></td><td width="50%" align="center"><img src="docs/images/readme/evidence-desktop.webp" alt="Evidence section with a stacked breakdown, latency ranges, and a limit" width="100%" /><br /><sub><b>Evidence</b> · <code>ev-metrics</code> values in tables beside integer-coordinate bars</sub></td></tr>
</table>

## Quick start

### Build and Node.js CLI

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download/) (`moon`). `hosts/js/cli.mjs` reads UTF-8 Markdown from `stdin`, writes UTF-8 HTML5 (`exit 0`) or JSON diagnostics (`exit 1`) to `stdout`, and accepts `--wasm`, `--config`, `--expand-all`, `--flags <int>`, and `--version` (reads the package version from root `moon.mod`):

```bash
moon build --target wasm --release
WASM=_build/wasm/release/build/wasm_abi/wasm_abi.wasm

node hosts/js/cli.mjs --version
node hosts/js/cli.mjs --wasm "$WASM" < docs/ADR/000003.md > adr-000003.html
node hosts/js/cli.mjs --wasm "$WASM" --expand-all < docs/ADR/000003.md > adr-print.html
node hosts/js/cli.mjs --wasm "$WASM" --config path/to/docdag.yaml < path/to/0001.md > adr.html
```

### Wasmtime (WASI Preview 1)

`hosts/wasmtime/runner.wat` preloads `wasm_abi.wasm` directly with no `--dir` capabilities. Pass `ERGOVIZ_FLAGS=1` for `--expand-all`; for schema injection, prepend `docdag.yaml` to `stdin` and set `ERGOVIZ_CONFIG_LEN` to its byte length:

```bash
WASM=_build/wasm/release/build/wasm_abi/wasm_abi.wasm
wasmtime run --preload ergoviz="$WASM" hosts/wasmtime/runner.wat < docs/ADR/000003.md > adr.html
wasmtime run --preload ergoviz="$WASM" --env ERGOVIZ_FLAGS=1 hosts/wasmtime/runner.wat \
  < docs/ADR/000003.md > adr-print.html

CFG_LEN=$(wc -c < path/to/docdag.yaml | tr -d ' ')
cat path/to/docdag.yaml path/to/0001.md | wasmtime run --preload ergoviz="$WASM" \
  --env "ERGOVIZ_CONFIG_LEN=${CFG_LEN}" hosts/wasmtime/runner.wat > adr.html
```

### Browser / Node.js ESM

`hosts/js/ergoviz-wasm.mjs` checks zero host imports, manages `alloc`/`dealloc`, and accepts a `Response`, `Uint8Array`, `ArrayBuffer`, or `WebAssembly.Module` (raw byte helpers: `compileRawBytes`, `compileRawBytesWithConfig`):

```js
import { loadErgoViz } from "./hosts/js/ergoviz-wasm.mjs";

const ergoviz = await loadErgoViz(await fetch("./wasm_abi.wasm"));
const result = ergoviz.compile(markdownText, {
  expandAll: false,
  configYaml: docdagYamlText, // optional; omit for default Profile A
});

if (result.ok) {
  console.log(result.html); // exact UTF-8 bytes in result.rawBytes
} else {
  console.error(result.diagnostics); // sorted [{ code, plane, line, col, message }]
}
```

## Input format

**Profile A frontmatter:** Parsed by a strict YAML subset (no anchors, aliases, merge keys, tags, flow mappings, tabs, or implicit type coercion; quote scalars containing `: `). Required keys: `title`, `date` (`YYYY-MM-DD`), `status` (`proposed | accepted | superseded | withdrawn`), `affected_components` (non-empty string list). Optional keys: `tags`, `depends-on`, `supersedes` (6-digit zero-padded IDs).

**`docdag.yaml` schema injection:** Passing a repository's `docdag.yaml` overrides `id_width` (`1..=12`), `status_values`, `fields`, `edges`, and `sections` (heading level `1..=6`, `|` aliases, and ordering) under the same Plane 1 validation without host filesystem I/O.

**Headings and Markdown features:**
- Default required H2 order: `Status`, `Context`, `Decision`, `Consequences`. Recognized section aliases set where a section appears and how it is laid out: `Status` (`ステータス`), `Context` (`コンテキスト`), `Decision` (`決定`), `Consequences` (`影響とトレードオフ`, `帰結`), `Evidence` (`Benchmarks`, `根拠`, `根拠（調査結果・出典）`), `Alternatives` (`Considered Alternatives`, `Alternatives Considered`, `Options Considered`, `検討した代替案`, `代替案と棄却理由`), `Related` (`Related ADRs`, `Related Decisions`, `関連ADR`, `関連 ADR`). Any other H2 is kept as an ordinary section after `Evidence`.
- **Nested list tables:** Indented GFM pipe tables (header row + `| --- |` delimiter) inside bullet or ordered lists are parsed as tables with inline formatting and `id_width` reference checks inside cells.
- **Two-column bold-lead lists:** List items starting with bold text ending in one delimiter (`。`, `：`, `:`, `.`) with UAX #11 width `<= 40` units and trailing body text or child blocks render in a 2-column key/value grid on desktop and stack on mobile.

### Allowlisted slot keywords

Slots are extracted strictly by exact match after stripping at most one trailing punctuation character (`。`, `：`, `:`, `.`). Placeholders (`""`, `"-"`, `"なし"`, `"none"`, `"n/a"`) are ignored. Under `Consequences`, both `section_level + 1` headings (default H3) and bold-lead list items (outside an allowlisted H3) populate all five slots; under `Context` and `Evidence`, bold-lead list items populate `Unknowns` only.

| Slot | Allowed exact keywords |
|---|---|
| **Unknowns** | `Unknowns`, `Unverified`, `Open Questions`, `未確認`, `未確認事項`, `確かめていないこと` |
| **Revisit Threshold** | `Revisit Threshold`, `Verification Gates`, `決定を覆す条件`, `決定を覆す条件（Threshold）`, `今後の検証ゲート`, `見直し条件` |
| **Pros** | `Pros`, `Gains`, `Benefits`, `得るもの`, `メリット`, `利点` |
| **Cons / Tradeoffs** | `Cons`, `Cons / Tradeoffs`, `Tradeoffs`, `Losses`, `失うもの`, `デメリット`, `トレードオフ` |
| **Risks** | `Risks`, `Accepted Risks`, `引き受けるリスク`, `リスク` |

### Typed `ev-*` fenced blocks

All four `ev-*` fences use the strict YAML subset parser and reject unknown or duplicate keys in Plane 1.

| Block | Required keys | Optional keys & enums | Limits & rendering |
|---|---|---|---|
| `ev-compare` | `options` (`>= 2` `key: label`), `criteria` (`>= 1` `- name: [ratings]`), `verdict` (declared option key) | Ratings: `低`, `中`, `高`, `low`, `mid`, `high`, `?` (higher is better) | Rating count must match `options`; unique criterion names |
| `ev-tree` | `title`, `children` (non-empty) | Node: scalar label, or mapping (`label`, `note?`, `children?`) | Flat depth-1 renders as list; SVG if `<= 15` nodes, depth `1..=4`, `label <= 24` and `note <= 28` UAX #11 units, else HTML+CSS tree |
| `ev-flow` | `title`, `steps` (`1..=32`) | `lanes` (`0..=8`: `id`, `label`), `edges` (`0..=64`: `from`, `to`, `label?`; omit for sequential chain, `edges: []` for none). Step: `id`, `label`, `lane?`, `note?`, `kind?` (`step` \| `gate` \| `start` \| `end`, default `step`), `zone?` (`neutral` \| `reversible` \| `gate` \| `irreversible`, default `neutral`) | Unique lane/step `id`s; `lane`/`from`/`to` must be declared. One HTML track: horizontal for `2..=6` steps when the width allows, else vertical. Labelled or non-sequential edges are written as `Next: ...` |
| `ev-metrics` | `title`, plus non-empty `breakdown` and/or `bars` | `unit`, `breakdown` (`1..=16`: `label`, `value`, `tone?`, sum `> 0`, default `neutral`), `bars` (`1..=32`: `label`, `value` XOR `min`+`max` with `min <= max`, `note?`, `tone?`, default `accent`), `threshold` (`value`, `label?`; requires `bars`, `value > 0`). `tone`: `ok \| warn \| danger \| accent \| neutral` | Non-negative decimal `0..=1_000_000_000`, up to 3 fractional digits (`Int64` milli-units, no floats). Labels and values are HTML tables; SVG draws only the bars. The threshold is always written out, and `threshold > 2 * max(bars)` is marked `beyond this scale` instead of drawn |

````markdown
```ev-compare
options:
  linear: Linear WASM
  gc: WasmGC
criteria:
  - Portability: [high, low]
  - Memory use: [mid, ?]
verdict: linear
```

```ev-tree
title: Compiler Pipeline
children:
  - label: Layer 1
    note: Fail-closed
    children: [YAML subset, Markdown]
  - label: Layer 2
    note: Zero-JS
    children: [HTML5 and CSP, Compact SVG]
```

```ev-flow
title: Dual-Write Migration
lanes:
  - id: app
    label: Application
  - id: db
    label: Storage
steps:
  - id: dual
    label: Enable dual write
    lane: app
    kind: start
    zone: reversible
  - id: check
    label: Verify parity
    note: Zero drift for 7d
    kind: gate
    zone: gate
  - id: drop
    label: Drop legacy table
    lane: db
    kind: end
    zone: irreversible
edges:
  - from: dual
    to: check
  - from: check
    to: drop
    label: pass
```

```ev-metrics
title: Compile Latency (p95)
unit: ms
breakdown:
  - label: Parse and validate
    value: 1.4
    tone: accent
  - label: Layout and render
    value: 2.1
    tone: ok
bars:
  - label: Small ADR
    value: 3.5
    tone: ok
  - label: Large ADR
    min: 11.2
    max: 14.8
    note: 200 KB input
    tone: warn
threshold:
  value: 50
  label: Budget
```
````

## Output & WASM ABI

- **One continuous document:** Every section is visible by default and each source block appears once, so in-page search and deep links reach all of it. There are no tabs, form controls, or hidden panels.
  1. **Header:** the ADR's own node in the decision graph. The center shows status, whether it is binding, title, ID (when the H1 starts with `ADR-<digits>`), date, components, and the `ev-compare` recommendation. The left lists `Supersedes` and `Depends on`. The right lists up to three `Revisit if` conditions, Plane 2 signals, and `Unknowns` with a count, each linked to its place in the text.
  2. **Index:** a sticky section list on wide viewports, with H3 links under sections that have two or more.
  3. **Sections:** `Decision`, `Alternatives`, `Consequences`, `Context`, `Evidence`, other H2s, `Status`, `Related`. An ADR that is not in force starts with `Status`. `Status` and `Date` sections that only repeat the frontmatter are omitted.
  4. **Alternatives:** the `ev-compare` table, then each option beside its reason. `Rejected` / `Adopted` appears only when the source says so.
  5. **Consequences:** allowlisted slots in two columns, marked `+`, `−`, `!`, `?`, and `↺`. Anything else stays in place as ordinary text.
- **Expand / print & media support:** `--expand-all` (`flags & 1`) sets `open` on every `<details>`. `@media print` drops the index and solid surfaces. `<html lang>` is set to `"ja"` if the title or headings contain Hiragana/Katakana (`U+3040..U+30FF`), else `"en"`. Locks `color-scheme: light` and includes `forced-colors: active` and `prefers-reduced-motion`.
- **Related ADRs table:** Combines `supersedes`, `depends-on`, body `[[NNNNNN]]` refs, and descriptions from a `Related` section into one row per ID, keeping the strongest relation (`supersedes` > `depends-on` > `mentioned`) and sorting by relation, then Unicode scalar. References in the text show the bare ID and link to its row.
- **Strict `<meta>` CSP:** Single static `<style>` block; first child of `<head>` is:
  `default-src 'none'; script-src 'none'; object-src 'none'; img-src 'none'; base-uri 'none'; form-action 'none'; style-src-elem 'sha256-<base64>'; style-src-attr 'none';`
  Raw HTML is escaped as text, `javascript:`/`data:`/`vbscript:` links are neutralized, external links add `rel="noopener noreferrer"`, and no `style="..."` or `url(#...)` attributes are emitted.
- **Core WASM ABI:** Zero host imports. Five exports: `memory`, `alloc`, `dealloc`, `compile_utf8(ptr, len, flags)`, and `compile_utf8_with_config(doc_ptr, doc_len, cfg_ptr, cfg_len, flags)` (`cfg_len == 0` uses default Profile A). Both return an 8-byte little-endian envelope `[status: u32, payload_len: u32, payload: utf8]` (`0` = HTML5, `1` = sorted JSON diagnostics). Invalid UTF-8, bad bounds, inputs over 4 MiB, and unknown flag bits return diagnostics instead of trapping.
- **Exit codes (`cli.mjs` / `runner.wat`):** `0` = compiled HTML5 on `stdout`; `1` = validation/ABI JSON diagnostics on `stdout`; `2` = CLI usage, env-var, or host error (`stderr` on `cli.mjs`).

## Repository map

```text
moon.mod               # Root MoonBit manifest (source = "src", preferred_target = "wasm")
docdag.yaml            # DocDag v0.9 schema and graph rules for docs/ADR/
src/
  ir/                  # DocumentIR, CorpusSchema, RenderOptions, Diagnostic, JSON serializer
  yaml/                # Strict YAML subset parser with line/col spans
  markdown/            # ADR-scoped Markdown parser (nested list tables, ev-* fences, [[NNNNNN]])
  validate/            # Layer 1 Two-Plane validator (Profile A, docdag.yaml, slots, ev-* blocks)
  outline/             # Pure structure extraction: leads, slots, options, section order, related ADRs
  crypto/              # FIPS 180-4 SHA-256 and Base64 for CSP <style> hashing
  layout/              # UAX #11 width, title size steps, Reingold-Tilford tree, and metrics scales
  render/              # Layer 2 Zero-JS single-document HTML5/CSS/SVG emitter and strict <meta> CSP
  compiler/            # Top-level pipeline: parse_and_validate, render_html, compile, compile_with_config
  wasm_abi/            # Core WASM linear-memory ABI (5 exports, 0 imports)
hosts/
  js/                  # ESM wrapper (ergoviz-wasm.mjs) and Node.js CLI (cli.mjs)
  wasmtime/            # WASI Preview 1 WAT runner (runner.wat)
scripts/               # Stdlib Python agent harness (harness/) and lint runner (lint/run.sh)
tests/                 # Pytest suites for harness checks and Node.js/Wasmtime parity & security
fixtures/              # Synthetic sample ADR fixtures (including readme-sample-adr.md)
docs/ADR/              # Architecture Decision Records (000001-000013, queried via docdag)
CHANGELOG.md           # Keep a Changelog history (version sections must match moon.mod)
RELEASING.md           # Tag-push and workflow_dispatch release paths
```

## Development

Requires `moon`, `node`, `wasmtime`, `docdag`, and `pytest`. Run from the repository root:

```bash
moon fmt --check
moon check --target wasm --deny-warn
moon test --target wasm
python3 -m pytest -q tests
./scripts/lint/run.sh repo
docdag validate --immutable-since origin/main
docdag lint --strict
```

Package version lives only in `moon.mod`. See [RELEASING.md](RELEASING.md) for cutting a GitHub Release and [CHANGELOG.md](CHANGELOG.md) for released notes.

## ADRs

| ADR | Summary | Status | Affected Components |
|---|---|---|---|
| [000001](docs/ADR/000001.md) | DocDag ADR graph validation and shared 3-agent harness | `accepted` | `harness`, `docs`, `ci`, `repo-wide` |
| [000002](docs/ADR/000002.md) | Extend `docdag.yaml` and harness for the MoonBit compiler workspace | `accepted` | `harness`, `docs`, `tooling` |
| [000003](docs/ADR/000003.md) | Single DocDag ADR compiler scope and Two-Plane verification contract | `accepted` | `compiler`, `docs` |
| [000004](docs/ADR/000004.md) | Profile A input mapping, strict `ev-*` grammar, and zero-dependency parsers | `accepted` | `compiler` |
| [000005](docs/ADR/000005.md) | MoonBit linear WASM target, determinism rules, and minimal Core WASM UTF-8 ABI | `accepted` | `compiler`, `tooling` |
| [000006](docs/ADR/000006.md) | Single self-contained Zero-JS HTML/CSS/SVG output contract and strict `<meta>` CSP | `accepted` | `compiler` |
| [000007](docs/ADR/000007.md) | Core WASM UTF-8 envelope format and `flags` bitmask contract | `accepted` | `compiler`, `tooling` |
| [000008](docs/ADR/000008.md) | Multi-repository ADR support via `docdag.yaml` schema injection and WASM ABI extension | `accepted` | `compiler`, `tooling` |
| [000009](docs/ADR/000009.md) | Zero-JS 5-lens console UI, allowlisted slot extraction, nested list tables, and `ev-flow` / `ev-metrics` blocks | `accepted` | `compiler`, `docs` |
| [000010](docs/ADR/000010.md) | v0.1.0 release versioning SoT, CHANGELOG, and tag / workflow_dispatch release CI | `accepted` | `ci`, `tooling`, `docs`, `harness` |
| [000011](docs/ADR/000011.md) | Light-only deep-forest header and crisp white workpane color contract | `accepted` | `compiler`, `docs` |
| [000012](docs/ADR/000012.md) | Structure extraction from explicit Markdown (bold leads, options, slots, related ADRs) | `accepted` | `compiler` |
| [000013](docs/ADR/000013.md) | Single continuous document with the ADR's own decision node as header, replacing the 5 lenses | `accepted` | `compiler`, `docs` |

## Limitations

- Single-document scope only: referenced `[[NNNNNN]]` IDs are checked for digit width, not existence in the repository.
- Input size is capped at 4 MiB (`4_194_304` UTF-16 code units).
- `img-src 'none'` forbids external and `data:` raster images; only compiler-generated inline SVGs are rendered.
- `ev-metrics` accepts non-negative decimals up to `1_000_000_000` with at most 3 fractional digits; negative values and scientific notation are rejected.
- Current-section highlighting in the index uses `:target-current`; browsers without it show the same links without the highlight.

## License

[Apache License 2.0](LICENSE)
