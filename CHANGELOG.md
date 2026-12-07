# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-07

Structural visualization for real-world ADRs and a light-only palette. The Core
WASM ABI (five exports, zero host imports) is unchanged.

### Added

- Overview KPI tiles (Decisions, Options, Tradeoffs, Unknowns, Evidence,
  Related) that switch lenses without JavaScript, plus a decision map built
  from explicit headings and numbered or bulleted decisions.
- Sticky outline rail for the active lens on wide viewports (hidden on narrow
  screens, with `--expand-all`, and in print).
- Option cards for alternatives, with Rejected / Adopted badges shown only when
  the source states the verdict explicitly.
- Evidence index (code citations, links, ADR references per group) and a
  related-ADR table, plus a collapsed dependency list in the header when an ADR
  has seven or more references.
- New pure `outline` package that extracts these structures from the parsed
  Markdown without inferring or summarizing prose.

### Changed

- Bold-lead slot extraction accepts a delimiter outside the bold span
  (`**Gains**: ...`) and matches allowlisted terms by boundary-delimited prefix,
  so tradeoff boards and Unknowns populate from typical ADRs.
- The zero-Unknowns card is replaced by an Unknowns KPI tile.
- Bold-lead lists choose a two-column or stacked layout per list.
- The console uses a light-only forest and white palette; the OS-linked dark
  mode is removed (forced-colors and reduced-motion support remain).
- README screenshots regenerated for the new console.

## [0.1.0] - 2026-12-05

Initial public release of ErgoViz: a deterministic, Zero-JS, zero-dependency
single-ADR compiler for DocDag, implemented in MoonBit (`--target wasm`).

### Added

- Pure two-stage compiler pipeline (`parse_and_validate` → `render_html`) with
  Two-Plane validation (Plane 1 fail-closed structural checks; Plane 2
  fail-open epistemic signals from explicit Unknowns / `?` ratings).
- Profile A ADR input mapping (strict YAML subset frontmatter, required
  Status / Context / Decision / Consequences headings) plus optional
  `docdag.yaml` schema injection for multi-repository corpora.
- Typed `ev-compare`, `ev-tree`, `ev-flow`, and `ev-metrics` fenced blocks with
  integer / fixed-point SVG layouts and HTML fallbacks.
- Zero-JS five-lens HTML5 console (Overview & Flow, Alternatives, Tradeoffs &
  Unknowns, Evidence & Context, Graph & Full Text) with print / `--expand-all`
  support, dark / forced-colors / reduced-motion media queries, and allowlisted
  slot extraction (Unknowns, Revisit Threshold, Pros, Cons / Tradeoffs, Risks).
- Strict `<meta>` CSP (`style-src-elem 'sha256-...'`, no scripts, no external
  assets) and Core WASM linear-memory ABI (`memory`, `alloc`, `dealloc`,
  `compile_utf8`, `compile_utf8_with_config`) with zero host imports.
- Dual hosts: Node.js ESM wrapper / CLI (`hosts/js`) and Wasmtime Preview 1 WAT
  runner (`hosts/wasmtime`), with byte-identical output for the same input.
- DocDag-managed ADR corpus, stdlib-only agent harness, and GitHub Actions for
  ADR graph checks, harness lint, MoonBit compiler verification, and tagged
  releases (`moon.mod` version is the single source of truth).

[0.2.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.2.0
[0.1.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.1.0
