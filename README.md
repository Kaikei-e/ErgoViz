# ErgoViz

Deterministic, Zero-JS, zero-dependency single-ADR compiler for [DocDag](https://github.com/Kaikei-e/DocDag), written in [MoonBit](https://www.moonbitlang.com/) (`--target wasm`).

ErgoViz validates a single DocDag Architecture Decision Record (ADR) and compiles it into a self-contained HTML5 document for offline review, archiving, and printing—with zero runtime network calls, zero client-side JavaScript, and byte-for-byte identical output across browsers, Node.js, and Wasmtime.

## Why ErgoViz & the Two-Plane Contract

ErgoViz is a pure compiler (`compile(source, options) -> Result[String, Array[Diagnostic]]`) split into two stages—Layer 1 (`parse_and_validate`) and Layer 2 (`render_html`). It never summarizes, rewrites, or guesses from prose; every summary card, comparison table, and tree diagram is mapped strictly from explicit document syntax. Cross-document graph checks (`depends-on`, `supersedes`, cycle detection, immutability) remain the single responsibility of `docdag validate`.

Validation follows a **Two-Plane Contract**:

- **Plane 1 — Structural Integrity (Fail-Closed)**: Any single-document structural error (missing or malformed frontmatter, invalid calendar date, missing or out-of-order required H2 sections, malformed `ev-compare` / `ev-tree` syntax, mismatched comparison columns, unknown `verdict`, or invalid `[[NNNNNN]]` reference syntax) aborts compilation with sorted line/column diagnostics and emits **no HTML**.
- **Plane 2 — Epistemic Uncertainty (Fail-Open + Non-Blocking Audit Signals)**: Unknowns are first-class values rather than errors so early `status: proposed` ADRs are never pressured into fake certainty. Explicit `### Unknowns` / `### 未確認` entries and `?` cells in `ev-compare` are surfaced prominently above the fold alongside two deterministic, non-blocking visual audit signals computed without extra syntax:
  1. Highlighting `verdict` cells rated `低`/`low`, `?`, or lower than an alternative.
  2. Flagging when the `verdict` scores highest on every criterion while `### Cons / Tradeoffs` is empty.

## Key Guarantees

- **Zero external dependencies**: Core compiler packages depend only on `moonbitlang/core` (custom strict YAML subset parser, ADR-scoped Markdown parser, pure MoonBit FIPS 180-4 SHA-256 + Base64, and clean-room Reingold–Tilford compact tree layout with UAX #11 East Asian Width estimation). Host wrappers (`hosts/js/`, `hosts/wasmtime/runner.wat`) and repo tooling (`scripts/harness/`) also carry zero third-party dependencies.
- **Zero host imports & minimal Core WASM ABI**: The release linear-memory module (`wasm_abi.wasm`) declares **zero** WebAssembly imports and exports five symbols: `memory`, `alloc`, `dealloc`, `compile_utf8`, and `compile_utf8_with_config`. Both `compile_utf8(ptr, len, flags)` (default Profile A) and `compile_utf8_with_config(doc_ptr, doc_len, cfg_ptr, cfg_len, flags)` (optional `docdag.yaml` schema injection; `cfg_len == 0` falls back to default Profile A) return an 8-byte little-endian envelope `[status: u32, payload_len: u32, payload: utf8]` (`status = 0` for UTF-8 HTML5, `status = 1` for sorted UTF-8 JSON diagnostics). Malformed UTF-8, invalid bounds, inputs over 4 MiB, and unknown reserved flag bits return structured diagnostics instead of trapping.
- **Self-contained Zero-JS HTML5 & strict `<meta>` CSP**: Output embeds a single fixed `<style>` block and places a strict `<meta http-equiv="Content-Security-Policy">` as the very first child of `<head>`:
  - `default-src 'none'; script-src 'none'; object-src 'none'; img-src 'none'; base-uri 'none'; form-action 'none'; style-src-elem 'sha256-<base64>'; style-src-attr 'none';`
  - Zero inline `style="..."` attributes anywhere in HTML or SVG, zero external resource URLs, raw HTML escaped as text, unsafe link schemes (`javascript:`, `data:`, `vbscript:`) neutralized, and `rel="noopener noreferrer"` added to external links.
- **Byte-for-byte SHA-256 determinism**: The same `.wasm` binary produces SHA-256-identical UTF-8 output across browsers, Node.js, and Wasmtime—using explicit `@utf8.encode` / `@utf8.decode` boundaries, integer SVG coordinates, explicit sorting, and zero clock, locale, or RNG dependencies.

## Input Format (Profile A & Typed Blocks)

ErgoViz compiles **Profile A** (DocDag-compatible ADR) documents:

- **Frontmatter**: Strict YAML subset (no anchors, aliases, merge keys, tags, or implicit type coercion; quote scalars containing `: `). Required keys: `title`, `date` (`YYYY-MM-DD`), `status` (`proposed | accepted | superseded | withdrawn`), `affected_components` (non-empty string list). Optional keys: `tags`, `depends-on`, `supersedes` (6-digit zero-padded IDs).
- **Optional `docdag.yaml` schema injection**: Pass a target repository's `docdag.yaml` (`--config <docdag.yaml>` on Node CLI, `configYaml` on JS ESM, or `ERGOVIZ_CONFIG_LEN` on Wasmtime) to override `id_width` (1–12 digits), `status_values`, `fields`, `edges`, and `sections` (including `|` heading aliases and ordering) while keeping Plane 1 Fail-Closed validation and zero host filesystem I/O.
- **Required H2 sections (fixed order)**: `## Status`, `## Context`, `## Decision`, `## Consequences` (additional H2 sections such as `## Related ADRs` are permitted).
- **Explicit `## Consequences` H3 slots**: `### Unknowns` (or `### 未確認`), `### Revisit Threshold` (or `### 決定を覆す条件` / `### 決定を覆す条件（Threshold）`), and `### Cons / Tradeoffs` (plus `### Pros`).
- **`ev-compare` blocks**: `options` (≥ 2 keys), `criteria` (`- <name>: [<ratings...>]` matching option count), and `verdict` (must exist in `options`). Allowed rating tokens are `{低, 中, 高, ?}` and English aliases `{low, mid, high, ?}`, where higher (`高` / `high`) is always more desirable.
- **`ev-tree` blocks**: `title` and non-empty `children` (scalar leaf or `label:` + optional `note:` + optional `children:`). Flat depth-1 lists render as structured lists; compact trees within compile-time node/depth/width bounds render as accessible inline SVG; larger or long-label trees automatically fall back to HTML+CSS orthogonal connector trees.

````markdown
---
title: Choose Core WASM ABI for ADR compilation
date: 2026-06-15
status: proposed
affected_components:
  - compiler
tags:
  - wasm
depends-on:
  - "000003"
---

## Status

Proposed (depends on [[000003]]).

## Context

Compile a single DocDag ADR to self-contained HTML across browsers and CLI hosts.

## Decision

```ev-compare
options:
  linear: Linear WASM
  gc: WasmGC
criteria:
  - Portability: [高, 低]
  - Memory efficiency: [中, ?]
  - Runtime compatibility: [high, mid]
verdict: linear
```

```ev-tree
title: Compiler Pipeline
children:
  - label: Layer 1
    note: Fail-closed
    children:
      - YAML subset
      - Markdown
  - label: Layer 2
    note: Zero-JS
    children:
      - HTML5 & CSP
      - Compact SVG
```

## Consequences

### Pros

- Identical `.wasm` output across browsers, Node.js, and Wasmtime.

### Cons / Tradeoffs

- Host wrappers explicitly manage `alloc` / `dealloc` buffers.

### Unknowns

- Peak memory usage on very large ADRs (> 1 MiB).

### Revisit Threshold

- Revisit if WasmGC Component Model reaches universal browser and Wasmtime support.
````

## Quickstart

### 1. Build the Core WASM binary

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download/) (`moon`).

```bash
moon build --target wasm --release
```

This produces `_build/wasm/release/build/wasm_abi/wasm_abi.wasm`.

### 2. Compile via Node.js CLI

`hosts/js/cli.mjs` reads UTF-8 Markdown from `stdin` and writes UTF-8 HTML5 (exit `0`) or JSON diagnostics (exit `1`) to `stdout` (host/usage errors exit `2` on `stderr`).

```bash
# Default (supplementary <details> sections collapsed)
node hosts/js/cli.mjs --wasm _build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  < docs/ADR/000003.md > adr-000003.html

# Print / archive mode (sets flag bit 0: open all <details>)
node hosts/js/cli.mjs --wasm _build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  --expand-all < docs/ADR/000003.md > adr-000003-print.html

# Multi-repository schema injection via docdag.yaml
node hosts/js/cli.mjs --wasm _build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  --config path/to/docdag.yaml < path/to/0001.md > adr-0001.html
```

### 3. Compile via Wasmtime (WASI Preview 1)

`hosts/wasmtime/runner.wat` preloads the same `.wasm` binary with zero build steps, supports `ERGOVIZ_FLAGS=1` for `--expand-all`, and accepts optional `ERGOVIZ_CONFIG_LEN=<bytes>` (prepending raw `docdag.yaml` bytes on `stdin` so `--dir` filesystem capabilities are never required):

```bash
# Default
wasmtime run --preload ergoviz=_build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  hosts/wasmtime/runner.wat < docs/ADR/000003.md > adr-000003.html

# Print / archive mode (ERGOVIZ_FLAGS=1)
wasmtime run --preload ergoviz=_build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  --env ERGOVIZ_FLAGS=1 hosts/wasmtime/runner.wat \
  < docs/ADR/000003.md > adr-000003-print.html

# Multi-repository schema injection via ERGOVIZ_CONFIG_LEN (no --dir needed)
CFG_LEN=$(wc -c < path/to/docdag.yaml | tr -d ' ')
cat path/to/docdag.yaml path/to/0001.md | \
  wasmtime run --preload ergoviz=_build/wasm/release/build/wasm_abi/wasm_abi.wasm \
    --env "ERGOVIZ_CONFIG_LEN=${CFG_LEN}" hosts/wasmtime/runner.wat > adr-0001.html
```

### 4. Browser / Node.js ESM API

`hosts/js/ergoviz-wasm.mjs` validates zero host imports, manages `alloc`/`dealloc`, exposes `compileRawBytes` and `compileRawBytesWithConfig` for raw byte callers, and works with `Response`, `Uint8Array`, `ArrayBuffer`, or `WebAssembly.Module`:

```js
import { loadErgoViz } from "./hosts/js/ergoviz-wasm.mjs";

const ergoviz = await loadErgoViz(await fetch("./wasm_abi.wasm"));
const result = ergoviz.compile(markdownText, {
  expandAll: false,
  // Optional: inject a repository's docdag.yaml text (omit for default Profile A)
  configYaml: docdagYamlText,
});

if (result.ok) {
  // Self-contained Zero-JS HTML5 string (result.rawBytes holds exact UTF-8 bytes)
  console.log(result.html);
} else {
  // Sorted array of { code, plane, line, col, message }
  console.error(result.diagnostics);
}
```

## Repository Layout

```text
moon.mod               # Root MoonBit module manifest (source = "src", preferred_target = "wasm")
docdag.yaml            # DocDag v0.9 schema and graph rules for docs/ADR/
src/
  ir/                  # DocumentIR, CorpusSchema, RenderOptions, Diagnostic, deterministic JSON serializer
  yaml/                # Zero-dependency strict YAML subset parser with line/col spans
  markdown/            # ADR-scoped Markdown parser (blocks, inlines, ev-* fences, [[NNNNNN]] refs)
  validate/            # Layer 1 Two-Plane validator (Profile A, docdag.yaml schema, ev-compare, ev-tree)
  crypto/              # Pure MoonBit FIPS 180-4 SHA-256 and Base64 for CSP <style> hashing
  layout/              # UAX #11 width estimator & clean-room Reingold-Tilford compact tree layout
  render/              # Layer 2 Zero-JS HTML5/CSS/SVG emitter with strict <meta> CSP & XSS defenses
  compiler/            # Pure top-level pipeline: parse_and_validate, render_html, compile, compile_with_config
  wasm_abi/            # Core WASM linear-memory ABI exports (memory, alloc, dealloc, compile_utf8, compile_utf8_with_config)
hosts/
  js/                  # Zero-dependency ESM wrapper (ergoviz-wasm.mjs) and Node.js CLI (cli.mjs)
  wasmtime/            # WASI Preview 1 WAT runner (runner.wat) for wasmtime --preload
scripts/
  harness/             # Stdlib-only Python 3 agent harness CLI (ergoviz-harness)
  lint/                # Canonical lint entry point (run.sh)
tests/                 # Pytest suites for dual-host WASM parity/security and agent harness
docs/ADR/              # Architecture Decision Records (000001–000008, managed via docdag)
```

## Development & Verification

Run from the repository root (requires `moon`, `node`, `wasmtime`, `docdag`, and `pytest`):

```bash
# MoonBit formatting, type checking, and unit tests
moon fmt --check
moon check --target wasm --deny-warn
moon test --target wasm

# Full pytest suite (agent harness + Node.js/Wasmtime dual-host parity & security audit)
python3 -m pytest -q tests

# Unified repository lint gate (adr, harness, workflow-safety, moonbit, hygiene)
./scripts/lint/run.sh repo

# Inspect binding ADRs via DocDag
docdag query --binding
```

## Architecture Decision Records

Design contracts live under `docs/ADR/` and are validated by DocDag (`docdag.yaml`):

| ADR | Summary | Status | Affected Components |
|---|---|---|---|
| [000001](docs/ADR/000001.md) | DocDag ADR graph validation and shared 3-agent harness | `accepted` | `harness`, `docs`, `ci`, `repo-wide` |
| [000002](docs/ADR/000002.md) | Extend `docdag.yaml` and harness for the MoonBit compiler workspace | `accepted` | `harness`, `docs`, `tooling` |
| [000003](docs/ADR/000003.md) | Single DocDag ADR compiler scope and Two-Plane verification contract | `accepted` | `compiler`, `docs` |
| [000004](docs/ADR/000004.md) | Profile A input mapping, strict `ev-*` grammar, and zero-dependency parsers | `accepted` | `compiler` |
| [000005](docs/ADR/000005.md) | MoonBit linear WASM target, determinism rules, and minimal Core WASM UTF-8 ABI | `accepted` | `compiler`, `tooling` |
| [000006](docs/ADR/000006.md) | Single self-contained Zero-JS HTML/CSS/SVG output contract and strict `<meta>` CSP | `accepted` | `compiler` |
| [000007](docs/ADR/000007.md) | Core WASM UTF-8 envelope format and `flags` bitmask contract | `accepted` | `compiler`, `tooling` |
| [000008](docs/ADR/000008.md) | Multi-repository ADR support via `docdag.yaml` schema injection and backward-compatible WASM ABI extension | `accepted` | `compiler`, `tooling` |

## License

Licensed under the [Apache License 2.0](LICENSE).
