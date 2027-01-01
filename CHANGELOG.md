# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.4.0] - 2027-01-01

Repositories can pass the `docdag.yaml` they already use with DocDag. Output
without a `docdag.yaml` and the Core WASM ABI are unchanged.

### Added

- `Other frontmatter` section at the end of the page, with every key that has no
  other place on it, as written and in source order.
- With a `docdag.yaml`, references can have an `ADR-` prefix, a `#heading`, or a
  `|label`. Tokens that are not ADR IDs, such as `[[PM-2026-009]]`, stay in the
  text.
- One-line flow mappings such as `date: {required: true}` in `docdag.yaml`. They
  are still rejected in frontmatter and `ev-*` blocks.

### Changed

- With a `docdag.yaml`, undeclared frontmatter keys are accepted instead of
  failing with `E_FM_UNKNOWN_KEY`, fields without `type: list` may hold lists or
  nested values unless they are required, and a single value in a `type: list`
  field counts as a list of one.
- MoonBit API: `CorpusSchema`, `Frontmatter`, and `DocumentIR` have new fields
  and `Inline` has a new case, so code that builds or matches them needs an
  update.

## [0.3.0] - 2027-01-01

The compiled document is redesigned as one continuous page. Input format, Plane 1
validation, `--expand-all`, and the Core WASM ABI are unchanged; the emitted HTML
structure, class names, and CSP hash are not.

### Added

- Header drawn as the ADR's own node in the decision graph: ADRs it builds on to
  the left, status and title in the center, reopen conditions and unknowns to the
  right, each linked to its place in the text.
- Status shown by word, surface, and line style, with an explicit note on whether
  the decision is binding.
- Section index that stays in view on wide screens, and a clause list at the top
  of long decisions.
- Related ADRs table for every document that references another ADR, with one row
  per ID and links from the text.

### Changed

- All sections are visible by default and each source block appears once.
- Consequences are grouped by meaning in two columns with `+`, `−`, `!`, `?`, and
  `↺` marks.
- `ev-flow` is one HTML track, horizontal or vertical by available width, and
  `ev-metrics` puts labels and values in tables, so figure text stays readable on
  small screens.
- Alternatives whose reason starts with an explicit verdict (`却下。`) are marked
  Rejected or Adopted.
- `[[000001]]` references show the bare ID.

### Removed

- Five-lens tabs, KPI tiles, decision map cards, outline rail, evidence index,
  Spotlight toggle, dependency graph SVG, and the duplicated full-text archive.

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

[0.4.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.4.0
[0.3.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.3.0
[0.2.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.2.0
[0.1.0]: https://github.com/Kaikei-e/ErgoViz/releases/tag/v0.1.0
