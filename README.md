<h1 align="center">ErgoViz</h1>

<p align="center">
  Turns one Markdown ADR into one HTML page that shows what was decided,<br />
  whether it is in force, and what is still unknown.
</p>

<p align="center">
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/moonbit-compiler.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/moonbit-compiler.yml/badge.svg" alt="MoonBit compiler and dual-host verification" /></a>
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/harness-lint.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/harness-lint.yml/badge.svg" alt="Agent harness and boundary lint" /></a>
  <a href="https://github.com/Kaikei-e/ErgoViz/actions/workflows/adr-graph.yml"><img src="https://github.com/Kaikei-e/ErgoViz/actions/workflows/adr-graph.yml/badge.svg" alt="ADR graph check" /></a>
</p>

<p align="center"><img src="docs/images/readme/hero.webp" alt="A proposed ADR compiled by ErgoViz, on desktop and on a phone: status and title in the center, ADRs it builds on to the left, reopen conditions and unknowns to the right" width="100%" /></p>

ErgoViz lays out an ADR (architecture decision record) so that the first screen answers a reader's first questions. The full text follows on the same page.

- **The output is a single file.** It has no JavaScript, makes no network requests, and opens offline, so you can attach it to a review or archive it.
- **Nothing is guessed.** Every heading, table, and diagram on the page comes from something written in the ADR. ErgoViz does not summarize or rephrase.
- **Broken input stops the build; open questions do not.** A missing section is an error with a line number. An unknown is shown to the reader.
- **The same input gives the same bytes** in a browser, Node.js, and Wasmtime.

ErgoViz reads one ADR at a time. To check links between ADRs, such as cycles or IDs that do not exist, use [DocDag](https://github.com/Kaikei-e/DocDag), whose ADR format it follows.

## Quick start

You need [MoonBit](https://www.moonbitlang.com/download/) (`moon`) and Node.js.

```bash
git clone https://github.com/Kaikei-e/ErgoViz.git
cd ErgoViz
moon build --target wasm --release

node hosts/js/cli.mjs --wasm _build/wasm/release/build/wasm_abi/wasm_abi.wasm \
  < fixtures/readme-sample-adr.md > /tmp/sample.html
```

Open `/tmp/sample.html` in a browser. It is the page shown above.

To skip the build, download the `.wasm` file from a [release](https://github.com/Kaikei-e/ErgoViz/releases) and pass its path to `--wasm`. The [changelog](CHANGELOG.md) lists what each version changed.

## Reading the page

The screenshots come from [`fixtures/readme-sample-adr.md`](fixtures/readme-sample-adr.md), a made-up ADR. For the first one, only its `status` was changed.

**Is it in force?** The header shows the status with a word, a background, and a line style, so it does not depend on color alone. On the left are the ADRs this one builds on or replaces. On the right are the conditions that would reopen it and what nobody has checked yet, each linked to its place in the text.

<img src="docs/images/readme/status-desktop.webp" alt="The same ADR header as accepted, on solid forest green, and as superseded, on a pale surface with the title struck through" width="100%" />

**What will happen?** A rollout is drawn as a track that marks which steps can be undone.

<img src="docs/images/readme/decision-desktop.webp" alt="Decision section with a five-stage rollout track and a module tree" width="100%" />

**What else was considered?** Options are compared on the same criteria. A weak or unknown rating of the recommended option is flagged.

<img src="docs/images/readme/alternatives-desktop.webp" alt="Alternatives section with a comparison table and the reasons for each option" width="100%" />

**What is it based on?** Measurements appear as numbers next to bars.

<img src="docs/images/readme/evidence-desktop.webp" alt="Evidence section with a stacked breakdown, latency ranges, and a limit" width="100%" />

Consequences, context, and a table of related ADRs follow on the same page. All of it can be found with the browser's in-page search.

## Writing an ADR

This is a complete ADR that compiles as is:

```markdown
---
title: Store sessions in PostgreSQL
date: 2026-10-02
status: proposed
affected_components:
  - auth
depends-on:
  - "000012"
---

# ADR-000031: Store sessions in PostgreSQL

## Status

Proposed

## Context

Sessions live in the memory of each web server, so a deploy signs everyone out.

## Decision

Keep sessions in the PostgreSQL database chosen in [[000012]].

### Alternatives

- **Redis (rejected)**: one more service to run for a small amount of data.
- **Signed cookies**: no server state, but a session cannot be revoked.

## Consequences

- **Gains**: deploys no longer sign users out.
- **Losses**: every request reads the database once.
- **Unknowns**: the load at the morning peak has not been measured.
- **Revisit Threshold**: session reads exceed 20% of database time.
```

**Frontmatter.** `title`, `date`, `status`, and `affected_components` are required. `status` is `proposed`, `accepted`, `superseded`, or `withdrawn`. `tags`, `depends-on`, and `supersedes` are optional. Quote ADR IDs, and quote any value that contains `: `.

**Sections.** `Status`, `Context`, `Decision`, and `Consequences` are required, in that order. You can add `Alternatives`, `Evidence`, `Related ADRs`, or any heading of your own.

**Consequences.** Start a list item or a level-3 heading with one of these words to place it in the matching group. Other content stays where you wrote it.

| Group | Words |
|---|---|
| Gains | `Pros`, `Gains`, `Benefits`, `得るもの`, `メリット`, `利点` |
| Losses | `Cons`, `Cons / Tradeoffs`, `Tradeoffs`, `Losses`, `失うもの`, `デメリット`, `トレードオフ` |
| Risks | `Risks`, `Accepted Risks`, `引き受けるリスク`, `リスク` |
| Unknowns | `Unknowns`, `Unverified`, `Open Questions`, `未確認`, `未確認事項`, `未決事項`, `確かめていないこと`, `確かめていない範囲` |
| Revisit conditions | `Revisit Threshold`, `Verification Gates`, `見直し条件`, `決定を覆す条件`, `今後の検証ゲート` |

In `Context` and `Evidence`, list items that start with an Unknowns word are collected as well.

**Alternatives.** Start each option with a bold name. It is marked as rejected or adopted only if you say so, either in the name, as in `**Redis (rejected)**:`, or as the first word of the reason. The words are `rejected`, `adopted`, `chosen`, `却下`, `棄却`, `不採用`, and `採用`.

**References.** Write `[[000012]]` to mention another ADR. The page lists every mentioned ADR in one table. With a `docdag.yaml`, [more ways to write a reference](#other-adr-formats) are accepted.

<details>
<summary>Section names in Japanese, and other details</summary>

- Other accepted names for the recognized sections:

  | Section | Also accepted |
  |---|---|
  | `Status` | `ステータス` |
  | `Context` | `コンテキスト` |
  | `Decision` | `決定` |
  | `Consequences` | `影響とトレードオフ`, `帰結` |
  | `Alternatives` | `Considered Alternatives`, `Alternatives Considered`, `Options Considered`, `検討した代替案`, `代替案と棄却理由` |
  | `Evidence` | `Benchmarks`, `根拠`, `根拠（調査結果・出典）` |
  | `Related ADRs` | `Related Decisions`, `関連ADR`, `関連 ADR` |

  The four required sections must use their English names unless you pass a [`docdag.yaml`](#other-adr-formats) that allows others.
- `Alternatives` can be a section of its own or a level-3 heading inside `Decision`.
- A group word may be followed by more text after a space, `/`, `(`, `・`, `、`, `と`, or their full-width forms: `**Losses (cost)**:` counts as Losses. If several words match, the longest wins.
- `-`, `none`, `n/a`, and `なし` count as "nothing recorded".
- Lists whose items start with a bold name are laid out in two columns when every name is short enough.
- Tables work inside list items.
- Frontmatter and `ev-*` blocks use a strict subset of YAML: no anchors, aliases, tags, inline mappings, multi-line strings, tabs, or guessed types.

</details>

### Diagrams

Four fenced blocks draw figures from plain data. Unknown or repeated keys are errors, so a typo does not silently drop part of a figure.

**`ev-compare`** rates options against criteria. Ratings are `high`, `mid`, `low`, or `?` (also `高`, `中`, `低`); higher is always better.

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
````

**`ev-flow`** shows steps in order and whether each can be undone.

````markdown
```ev-flow
title: Dual-Write Migration
steps:
  - id: dual
    label: Enable dual write
    zone: reversible
  - id: check
    label: Verify parity
    note: Zero drift for 7 days
    kind: gate
    zone: gate
  - id: drop
    label: Drop legacy table
    kind: end
    zone: irreversible
```
````

**`ev-metrics`** shows shares of a total, or values and ranges against a limit.

````markdown
```ev-metrics
title: Compile Latency (p95)
unit: ms
bars:
  - label: Small ADR
    value: 3.5
    tone: ok
  - label: Large ADR
    min: 11.2
    max: 14.8
    tone: warn
threshold:
  value: 50
  label: Budget
```
````

**`ev-tree`** shows a hierarchy.

````markdown
```ev-tree
title: Compiler Pipeline
children:
  - label: Validate
    children: [YAML, Markdown]
  - label: Render
    note: No JavaScript
```
````

<details>
<summary>All keys and limits</summary>

| Block | Required | Optional | Limits |
|---|---|---|---|
| `ev-compare` | `options` (2 or more, `key: label`), `criteria`, `verdict` (one of the option keys) | | One rating per option in every criterion; criterion names must be unique |
| `ev-flow` | `title`, `steps` (`id`, `label`) | Per step: `note`, `lane`, `kind` (`step`, `gate`, `start`, `end`), `zone` (`neutral`, `reversible`, `gate`, `irreversible`). For the block: `lanes` (`id`, `label`), `edges` (`from`, `to`, `label`) | 32 steps, 8 lanes, 64 edges. Without `edges`, steps run in order; `edges: []` means no connections |
| `ev-metrics` | `title`, and `breakdown` or `bars` or both | `unit`, `threshold` (`value`, `label`; needs `bars`). `breakdown` items: `label`, `value`, `tone`. `bars` items: `label`, `value` or `min` and `max`, `note`, `tone`. `tone`: `ok`, `warn`, `danger`, `accent`, `neutral` | 16 breakdown items, 32 bars. Numbers from 0 to 1,000,000,000 with up to 3 decimals; no negatives or exponents |
| `ev-tree` | `title`, `children` | Per node: a plain label, or `label` with `note` and `children` | Drawn as a diagram when it has 15 nodes or fewer, counting the title, at most 4 levels below the title, and short labels; otherwise as an indented list |

A flow of 2 to 6 steps runs across the page when there is room, and down the page otherwise. A labelled edge, or one that skips a step, is written out as `Next: ...`. A threshold far beyond the bars is written out and marked `beyond this scale`.

</details>

## When an ADR does not compile

The compiler prints every problem it found as JSON, with its position, and produces no HTML. The real output is on one line:

```json
[
  {
    "code": "E_FM_INVALID_DATE",
    "plane": "plane1",
    "line": 3,
    "col": 7,
    "message": "Frontmatter 'date' must be a valid Gregorian calendar date in YYYY-MM-DD format (got '2026-02-30')"
  }
]
```

| Exit code | Meaning |
|---|---|
| `0` | HTML is on `stdout` |
| `1` | The ADR has errors; the JSON is on `stdout` |
| `2` | Wrong options, or the host failed; see `stderr` |

## Using it elsewhere

### Command line options

| Option | Effect |
|---|---|
| `--wasm <path>` | The compiled `.wasm` file (required) |
| `--config <path>` | A `docdag.yaml` with your repository's rules |
| `--expand-all` | Open every collapsed list, for archiving |
| `--flags <int>` | Raw flag bits; `1` is the same as `--expand-all` |
| `--version` | Print the version |

### JavaScript

```js
import { loadErgoViz } from "./hosts/js/ergoviz-wasm.mjs";

const ergoviz = await loadErgoViz(await fetch("./wasm_abi.wasm"));
const result = ergoviz.compile(markdownText, {
  expandAll: false,
  configYaml: docdagYamlText, // optional
});

if (result.ok) {
  console.log(result.html);
} else {
  console.error(result.diagnostics);
}
```

`loadErgoViz` accepts a `Response`, `Uint8Array`, `ArrayBuffer`, or `WebAssembly.Module`.

### Wasmtime

```bash
WASM=_build/wasm/release/build/wasm_abi/wasm_abi.wasm
wasmtime run --preload ergoviz="$WASM" hosts/wasmtime/runner.wat \
  < fixtures/readme-sample-adr.md > /tmp/sample.html
```

The runner needs no file access. To open every collapsed list, add `--env ERGOVIZ_FLAGS=1`. To pass a `docdag.yaml`, put it before the ADR on `stdin` and give its length in bytes:

```bash
CONFIG_LENGTH=$(wc -c < docdag.yaml | tr -d ' ')
cat docdag.yaml fixtures/readme-sample-adr.md | wasmtime run --preload ergoviz="$WASM" \
  --env "ERGOVIZ_CONFIG_LEN=${CONFIG_LENGTH}" hosts/wasmtime/runner.wat > /tmp/sample.html
```

### Other ADR formats

If your repository uses other section names, statuses, ID lengths, or frontmatter keys, pass its `docdag.yaml`. ErgoViz then checks ADRs against that file's `id_width`, `status_values`, `fields`, `edges`, and `sections`.

With a `docdag.yaml`, ErgoViz also accepts:

- **Other frontmatter keys.** A key that ErgoViz has no place for is shown as written, in an `Other frontmatter` section at the end of the page. Look there if something is missing from the header: a misspelled `supercedes` is kept, but not read as `supersedes`.
- **References with a prefix, a heading, or a label.** `[[ADR-000012]]`, `[[000012#Decision]]`, and `[[000012|Session storage]]` all refer to ADR 000012. Inside a table, write the `|` as `\|`.
- **Links to other documents.** A target that is not an ADR ID, such as `[[PM-2026-009]]`, stays in the text with its brackets.

Some things that DocDag accepts are still errors:

- A reference with the wrong number of digits, such as `[[0012]]` in a repository with six-digit IDs.
- Text between the title and the first section.
- In the frontmatter, an inline mapping such as `{name: Aoi}`, or a string that spans several lines.
- In `docdag.yaml`, an inline mapping that spans several lines or ends with a comma. On one line, as in `date: {required: true}`, it is fine.

## Technical reference

<details>
<summary>How the page is laid out</summary>

- Sections appear in this order: `Decision`, `Alternatives`, `Consequences`, `Context`, `Evidence`, other headings, `Status`, `Related ADRs`, `Other frontmatter`. For an ADR that is no longer in force, `Status` comes first.
- `Status` and `Date` sections that only repeat the frontmatter are left out, because the header already shows them.
- The section index stays in view on wide screens. Browsers that support `:target-current` highlight the current section; others show the same links without the highlight.
- The header lists up to three revisit conditions and three unknowns, with the number of any others.
- When the recommended option rates highest on every criterion but no drawbacks are recorded, the header points that out.
- The related ADRs table has one row per ID and shows the strongest relation: `supersedes`, then `depends-on`, then `mentioned`.
- The page language is `ja` if the title or a heading contains hiragana or katakana, otherwise `en`.
- The page is always light. It supports high-contrast mode, reduced motion, and printing.

</details>

<details>
<summary>Security</summary>

The first element in `<head>` is a content security policy that allows nothing except the page's own stylesheet, identified by its hash:

```text
default-src 'none'; script-src 'none'; object-src 'none'; img-src 'none'; base-uri 'none';
form-action 'none'; style-src-elem 'sha256-<base64>'; style-src-attr 'none';
```

Raw HTML in the ADR is shown as text. Links with `javascript:`, `data:`, or `vbscript:` are disabled, and external links get `rel="noopener noreferrer"`. Images are not supported; the only graphics are SVGs the compiler draws.

</details>

<details>
<summary>WebAssembly interface</summary>

The module imports nothing from the host and exports five names: `memory`, `alloc`, `dealloc`, `compile_utf8(ptr, len, flags)`, and `compile_utf8_with_config(doc_ptr, doc_len, cfg_ptr, cfg_len, flags)`. A `cfg_len` of 0 uses the default rules.

Both compile functions return a pointer to `[status: u32, payload_len: u32, payload: utf8]` in little-endian order. Status `0` means the payload is HTML, and `1` means it is JSON diagnostics. Invalid UTF-8, bad bounds, unknown flags, and input over 4 MiB return diagnostics instead of trapping.

In JavaScript, the object returned by `loadErgoViz` also has `compileRawBytes` and `compileRawBytesWithConfig`, which take and return bytes.

</details>

## Development

You need `moon`, `node`, `wasmtime`, [`docdag`](https://github.com/Kaikei-e/DocDag), and `pytest`.

```bash
moon test --target wasm
python3 -m pytest -q tests
./scripts/lint/run.sh repo
```

| Path | Contents |
|---|---|
| `src/yaml`, `src/markdown` | Parsers |
| `src/validate` | Checks that can stop the build |
| `src/outline` | Finds options, consequences, and references in the parsed text |
| `src/layout` | Text widths, tree positions, and bar scales |
| `src/render` | HTML, CSS, and SVG output |
| `src/ir`, `src/crypto`, `src/compiler`, `src/wasm_abi` | Shared types, hashing, the pipeline, and the WebAssembly interface |
| `hosts/` | Node.js and Wasmtime runners |
| `tests/` | Tests that run the compiled file in both hosts |
| `docs/ADR/` | Design decisions, written in Japanese |

The compiler uses only MoonBit's core library. A design change starts with an ADR; [ADR-000013](docs/ADR/000013.md) describes the current page, and `docdag query --binding` lists every decision in force. To publish a version, see [RELEASING.md](RELEASING.md).

## License

[Apache License 2.0](LICENSE)
