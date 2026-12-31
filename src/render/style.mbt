///|
const BUILTIN_CSS : String =
  #|:root {
  #|  color-scheme: light;
  #|  --ev-forest: #0d2621;
  #|  --ev-forest-2: #13352e;
  #|  --ev-on-forest: #f2f7f5;
  #|  --ev-on-forest-muted: #adc5bc;
  #|  --ev-mint: #5eead4;
  #|  --ev-paper: #ffffff;
  #|  --ev-paper-2: #f5f8f6;
  #|  --ev-ink: #111c19;
  #|  --ev-ink-2: #42544f;
  #|  --ev-line: #d4ded9;
  #|  --ev-line-strong: #8fa39b;
  #|  --ev-teal: #0f766e;
  #|  --ev-teal-tint: #eef8f5;
  #|  --ev-ochre: #b45309;
  #|  --ev-ochre-tint: #fef7e8;
  #|  --ev-crimson: #be123c;
  #|  --ev-sage: #5b6f68;
  #|  --ev-serif: "Iowan Old Style", "Palatino Linotype", Palatino, "Source Serif 4", "Noto Serif", Georgia, serif;
  #|  --ev-sans: "Hiragino Sans", "Yu Gothic UI", "Noto Sans CJK JP", "Noto Sans JP", system-ui, sans-serif;
  #|  --ev-mono: ui-monospace, "SFMono-Regular", "Cascadia Mono", "Noto Sans Mono CJK JP", "DejaVu Sans Mono", monospace;
  #|  --ev-index: 12.5rem;
  #|  --ev-gap: 2.5rem;
  #|  --ev-edge: 2rem;
  #|}
  #|:root:lang(ja) {
  #|  --ev-serif: "Hiragino Mincho ProN", "Yu Mincho", YuMincho, "BIZ UDPMincho", "Noto Serif CJK JP", "Noto Serif JP", serif;
  #|}
  #|*, *::before, *::after { box-sizing: border-box; }
  #|html { -webkit-text-size-adjust: 100%; scroll-padding-top: 1.5rem; }
  #|body, h1, h2, h3, h4, h5, h6, p, ul, ol, dl, dd, figure, pre, table { margin: 0; padding: 0; }
  #|ul, ol { list-style: none; }
  #|body {
  #|  background: var(--ev-paper);
  #|  color: var(--ev-ink);
  #|  font: 400 1rem/1.75 var(--ev-sans);
  #|  font-variant-numeric: tabular-nums;
  #|  text-autospace: normal;
  #|  line-break: strict;
  #|  overflow-wrap: break-word;
  #|}
  #|h1, h2, h3, h4 { text-wrap: balance; }
  #|:lang(ja) :is(h1, h2, h3, h4) { word-break: auto-phrase; }
  #|a { color: var(--ev-teal); text-underline-offset: 0.2em; text-decoration-thickness: 1px; }
  #|a:hover { text-decoration-thickness: 2px; }
  #|:focus-visible { outline: 3px solid var(--ev-teal); outline-offset: 2px; }
  #|.ev-page { max-width: 90rem; margin: 0 auto; }
  #|
  #|/* The header is this ADR's own node in the decision graph. */
  #|.ev-lineage {
  #|  display: grid;
  #|  grid-template-columns: calc(var(--ev-edge) + var(--ev-index) + var(--ev-gap)) minmax(0, 1fr) 23rem;
  #|}
  #|.ev-node {
  #|  grid-column: 2;
  #|  grid-row: 1;
  #|  container-type: inline-size;
  #|  display: flex;
  #|  flex-direction: column;
  #|  justify-content: space-between;
  #|  gap: 2.5rem;
  #|  min-height: 24rem;
  #|  padding: 2.25rem 2.5rem 2.5rem;
  #|  background: var(--ev-forest);
  #|  color: var(--ev-on-forest);
  #|}
  #|.ev-state { display: flex; flex-wrap: wrap; align-items: baseline; gap: 0 1rem; line-height: 1.4; }
  #|.ev-state-word { font-size: 1.5rem; font-weight: 700; color: var(--ev-mint); }
  #|.ev-state-word::first-letter { text-transform: uppercase; }
  #|.ev-state-note { font-size: 1rem; }
  #|.ev-title { font-family: var(--ev-serif); font-weight: 600; line-height: 1.36; font-feature-settings: "palt"; }
  #|.ev-title-xl { font-size: clamp(2.125rem, 10cqi, 4.25rem); line-height: 1.24; }
  #|.ev-title-l { font-size: clamp(1.875rem, 8.6cqi, 3.5rem); line-height: 1.26; }
  #|.ev-title-m { font-size: clamp(1.75rem, 6cqi, 2.625rem); line-height: 1.32; }
  #|.ev-title-s { font-size: clamp(1.5rem, 5.2cqi, 2.25rem); }
  #|.ev-choice { font-size: 1rem; line-height: 1.6; }
  #|.ev-title + .ev-choice { margin-top: -1rem; }
  #|.ev-choice + .ev-choice { margin-top: -2.25rem; }
  #|.ev-choice a { color: inherit; font-weight: 700; }
  #|.ev-node :focus-visible { outline-color: currentColor; }
  #|.ev-record { display: flex; flex-wrap: wrap; gap: 0 1.25rem; font-size: 0.875rem; line-height: 1.6; color: var(--ev-on-forest-muted); }
  #|.ev-id { font-family: var(--ev-mono); color: var(--ev-on-forest); }
  #|.ev-is-proposed .ev-node { background: var(--ev-paper); color: var(--ev-forest); border: 3px dashed var(--ev-forest); border-top: 0; }
  #|.ev-is-proposed .ev-state-word { color: var(--ev-ochre); }
  #|.ev-is-proposed .ev-record, .ev-is-other .ev-record { color: var(--ev-ink-2); }
  #|.ev-is-proposed .ev-id, .ev-is-other .ev-id { color: var(--ev-ink); }
  #|.ev-is-other .ev-node { background: var(--ev-paper); color: var(--ev-forest); border: 2px solid var(--ev-forest); border-top: 0; }
  #|.ev-is-other .ev-state-word { color: var(--ev-forest); }
  #|.ev-is-inactive .ev-node { background: var(--ev-paper-2); color: var(--ev-ink-2); border-bottom: 2px solid var(--ev-crimson); }
  #|.ev-is-inactive .ev-state-word { color: var(--ev-crimson); }
  #|.ev-is-inactive .ev-record { color: var(--ev-ink-2); }
  #|.ev-is-inactive .ev-id { color: var(--ev-ink); }
  #|.ev-is-inactive .ev-title { text-decoration: line-through; text-decoration-thickness: 2px; text-decoration-color: var(--ev-crimson); }
  #|
  #|/* Incoming edges: what this decision stands on. */
  #|.ev-in { grid-column: 1; grid-row: 1; display: flex; flex-direction: column; justify-content: center; gap: 1.75rem; padding: 2rem 0 2rem var(--ev-edge); }
  #|.ev-edge { position: relative; padding-right: 3.5rem; }
  #|.ev-edge-label { font-size: 0.8125rem; line-height: 1.5; color: var(--ev-ink-2); }
  #|.ev-edge-list { position: relative; }
  #|.ev-edge-list > li { position: relative; display: flex; align-items: center; min-height: 2.5rem; }
  #|.ev-edge-id { font-family: var(--ev-mono); font-size: 1rem; font-weight: 600; color: var(--ev-ink); text-decoration: none; padding: 0.375rem 0; }
  #|.ev-edge-id:hover { text-decoration: underline; }
  #|.ev-edge-list > li::after { content: ""; flex: 1; margin: 0 -1.75rem 0 0.75rem; border-top: 2px solid var(--ev-teal); }
  #|.ev-edge-list > li::before { content: ""; position: absolute; right: -1.75rem; top: 0; bottom: 0; border-right: 2px solid var(--ev-teal); }
  #|.ev-edge-list > li:only-child::before, .ev-edge-list:has(> li:only-child)::after { content: none; }
  #|.ev-edge-list > li:only-child::after { margin-right: -3.5rem; }
  #|.ev-edge-list > li:first-child::before { top: calc(50% - 1px); }
  #|.ev-edge-list > li:last-child::before { bottom: calc(50% - 1px); }
  #|.ev-edge-list::after { content: ""; position: absolute; right: -3.5rem; top: calc(50% - 1px); width: 1.75rem; border-top: 2px solid var(--ev-teal); }
  #|.ev-meta-more > summary { cursor: pointer; min-height: 1.5rem; }
  #|.ev-meta-more > summary:hover { text-decoration: underline; }
  #|.ev-meta-more .ev-edge-list > li { min-height: 2rem; }
  #|.ev-edge-supersedes .ev-edge-list > li::after, .ev-edge-supersedes .ev-edge-list::after { border-top: 2px dashed var(--ev-crimson); }
  #|.ev-edge-supersedes .ev-edge-list > li::before { border-right: 2px dashed var(--ev-crimson); }
  #|
  #|/* Outgoing edges: what would reopen it, and what nobody has checked. */
  #|.ev-out { grid-column: 3; grid-row: 1; display: flex; flex-direction: column; justify-content: center; gap: 1.75rem; padding: 2rem var(--ev-edge) 2rem 0; }
  #|.ev-open { position: relative; padding-left: 3rem; }
  #|.ev-open::before { content: ""; position: absolute; left: 0; top: 0.75rem; width: 2.25rem; border-top: 2px dashed var(--ev-forest); }
  #|.ev-open-title { display: flex; justify-content: space-between; align-items: baseline; font-size: 0.9375rem; font-weight: 700; line-height: 1.6; margin-bottom: 0.375rem; }
  #|.ev-open-count { font-size: 1.5rem; line-height: 1; }
  #|.ev-open-list > li { border-top: 1px solid var(--ev-line); }
  #|.ev-open-link { display: block; padding: 0.5rem 0; font-size: 0.875rem; line-height: 1.55; color: var(--ev-ink); text-decoration: none; }
  #|.ev-open-link:hover { text-decoration: underline; }
  #|.ev-open-text { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; }
  #|.ev-open-more { font-size: 0.8125rem; color: var(--ev-teal); }
  #|.ev-open-unknowns::before { border-top-color: var(--ev-ochre); }
  #|.ev-open-unknowns .ev-open-title { color: var(--ev-ochre); }
  #|.ev-open-weak::before { border-top-color: var(--ev-ochre); }
  #|.ev-open-weak .ev-open-title { color: var(--ev-ochre); }
  #|.ev-open-unknowns.ev-open-none .ev-open-title { color: var(--ev-ink-2); font-weight: 400; margin: 0; }
  #|.ev-open-unknowns.ev-open-none::before { border-top-color: var(--ev-line-strong); }
  #|
  #|/* Body: a sticky index and one continuous record. */
  #|.ev-body { display: grid; grid-template-columns: var(--ev-index) minmax(0, 1fr); gap: var(--ev-gap); padding: 2.5rem var(--ev-edge) 6rem; }
  #|.ev-index { position: sticky; top: 1.5rem; align-self: start; max-height: calc(100vh - 3rem); overflow-y: auto; font-size: 0.9375rem; line-height: 1.45; scroll-target-group: auto; }
  #|.ev-index-link { display: flex; justify-content: space-between; gap: 0.75rem; padding: 0.4375rem 0; color: var(--ev-ink); text-decoration: none; }
  #|.ev-index-link:hover { text-decoration: underline; }
  #|.ev-index-link:target-current { font-weight: 700; color: var(--ev-teal); }
  #|.ev-index-more { font-size: 0.8125rem; }
  #|.ev-index-more > summary { cursor: pointer; padding: 0.25rem 0; color: var(--ev-ink-2); }
  #|.ev-index-more a { display: block; padding: 0.3125rem 0 0.3125rem 0.875rem; color: var(--ev-ink-2); text-decoration: none; }
  #|.ev-index-more a:hover { text-decoration: underline; }
  #|.ev-index-more a:target-current { color: var(--ev-teal); font-weight: 700; }
  #|
  #|.ev-section + .ev-section { margin-top: 4.5rem; }
  #|.ev-section > * + * { margin-top: 1rem; }
  #|.ev-section-title { font-size: 1.5rem; font-weight: 700; line-height: 1.35; padding-top: 0.875rem; border-top: 2px solid var(--ev-forest); }
  #|.ev-section > .ev-section-title + * { margin-top: 1.25rem; }
  #|.ev-heading { font-weight: 700; line-height: 1.5; }
  #|.ev-h3 { font-size: 1.125rem; max-width: 46rem; }
  #|.ev-section > * + .ev-h3 { margin-top: 3rem; }
  #|.ev-h4 { font-size: 1rem; }
  #|.ev-no { font-family: var(--ev-serif); font-weight: 600; color: var(--ev-teal); }
  #|.ev-paragraph, .ev-list { max-width: 40rem; }
  #|.ev-lede { font-size: 1.125rem; line-height: 1.8; }
  #|.ev-lede.ev-paragraph { max-width: 45rem; }
  #|.ev-list > li { position: relative; padding-left: 1.375rem; }
  #|.ev-list > li + li { margin-top: 0.5rem; }
  #|.ev-list > li::before { content: ""; position: absolute; left: 0.25rem; top: 0.8em; width: 0.375rem; border-top: 2px solid var(--ev-line-strong); }
  #|.ev-list-ordered { counter-reset: ev-ol; }
  #|.ev-list-ordered > li { counter-increment: ev-ol; padding-left: 1.75rem; }
  #|.ev-list-ordered > li::before { content: counter(ev-ol) "."; border: 0; left: 0; top: 0; width: auto; color: var(--ev-ink-2); }
  #|.ev-list .ev-list { margin-top: 0.5rem; }
  #|.ev-link { overflow-wrap: anywhere; }
  #|.ev-heading .ev-inline-code, .ev-lead-key .ev-inline-code, .ev-option-title .ev-inline-code { font-size: 0.9375em; }
  #|.ev-inline-code { font-family: var(--ev-mono); font-size: 0.875em; background: var(--ev-paper-2); padding: 0.1em 0.3em; overflow-wrap: anywhere; }
  #|.ev-adr-ref { font-family: var(--ev-mono); font-size: 0.9375em; }
  #|.ev-code-block { background: var(--ev-forest); color: var(--ev-on-forest); font: 0.875rem/1.6 var(--ev-mono); padding: 1rem 1.25rem; overflow-x: auto; max-width: 54rem; }
  #|
  #|/* Clause list: the parts of the decision, before their full text. */
  #|.ev-clauses { border-bottom: 1px solid var(--ev-line); }
  #|.ev-clause > a { display: grid; grid-template-columns: 3rem minmax(0, 1fr); align-items: baseline; padding: 0.625rem 0; border-top: 1px solid var(--ev-line); color: var(--ev-ink); font-size: 1rem; font-weight: 600; line-height: 1.5; text-decoration: none; }
  #|.ev-clause:first-child > a { border-top-color: var(--ev-line-strong); }
  #|.ev-clause > a:hover { background: var(--ev-teal-tint); }
  #|.ev-clause .ev-no { font-size: 1.125rem; line-height: 1.2; }
  #|.ev-clauses-plain .ev-clause > a { grid-template-columns: minmax(0, 1fr); }
  #|
  #|/* Term rows: a bold lead beside its explanation. */
  #|.ev-list.ev-lead-list { max-width: none; border-bottom: 1px solid var(--ev-line); }
  #|.ev-list > .ev-lead-row { padding-left: 0; }
  #|.ev-list > .ev-lead-row + .ev-lead-row { margin-top: 0; }
  #|.ev-list:not(.ev-list-ordered) > .ev-lead-row::before { content: none; }
  #|.ev-list-ordered > .ev-lead-row { padding-left: 1.75rem; }
  #|.ev-list-ordered > .ev-lead-row::before { top: 0.875rem; }
  #|.ev-lead-row { display: grid; align-items: baseline; grid-template-columns: 14rem minmax(0, 40rem); gap: 0 2rem; padding-block: 0.875rem; border-top: 1px solid var(--ev-line); }
  #|.ev-lead-key { font-weight: 700; line-height: 1.6; }
  #|.ev-lead-row-plain > .ev-lead-val { grid-column: 1 / -1; }
  #|.ev-lead-val > * + *, .ev-lead-val > * + .ev-list { margin-top: 0.625rem; }
  #|.ev-lead-val > .ev-list:first-child { margin-top: 0; }
  #|
  #|/* Alternatives: name, verdict, reason. */
  #|.ev-options { border-bottom: 1px solid var(--ev-line); }
  #|.ev-option { display: grid; align-items: baseline; grid-template-columns: 16rem minmax(0, 40rem); gap: 0 2rem; padding: 1rem 0; border-top: 1px solid var(--ev-line); }
  #|.ev-option-rejected .ev-verdict { color: var(--ev-crimson); }
  #|.ev-option-adopted .ev-verdict { color: var(--ev-teal); }
  #|.ev-option-title { font-weight: 700; line-height: 1.6; }
  #|.ev-verdict { display: block; font-size: 0.875rem; font-weight: 400; }
  #|.ev-options-sub { margin-top: 0.75rem; }
  #|.ev-options-sub .ev-option { grid-template-columns: 11rem minmax(0, 1fr); padding: 0.75rem 0; }
  #|.ev-option-body > * + * { margin-top: 0.625rem; }
  #|
  #|/* Consequences: a ledger whose list marks carry the meaning. */
  #|.ev-ledger { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 2.5rem 3rem; }
  #|.ev-entry:last-child:nth-child(odd), .ev-entry-wide { grid-column: 1 / -1; }
  #|.ev-entry-title { font-size: 1.125rem; font-weight: 700; line-height: 1.5; padding-bottom: 0.5rem; border-bottom: 1px solid var(--ev-line-strong); }
  #|.ev-entry > * + * { margin-top: 0.75rem; }
  #|.ev-entry > .ev-list > li { padding-left: 1.75rem; }
  #|.ev-entry > .ev-list > li::before { border: 0; left: 0; top: 0; width: auto; font-weight: 700; }
  #|.ev-entry-gain > .ev-list > li::before { content: "+"; color: var(--ev-teal); }
  #|.ev-entry-loss > .ev-list > li::before { content: "\2212"; color: var(--ev-crimson); }
  #|.ev-entry-risk > .ev-list > li::before { content: "!"; left: 0.25rem; color: var(--ev-ochre); }
  #|.ev-entry-unknown > .ev-list > li::before { content: "?"; color: var(--ev-ochre); }
  #|.ev-entry-revisit > .ev-list > li::before { content: "\21BA"; color: var(--ev-forest); }
  #|
  #|/* Tables */
  #|.ev-table-scroll { overflow-x: auto; container-type: inline-size; }
  #|caption { max-width: 100cqi; }
  #|table { border-collapse: collapse; font-size: 0.9375rem; line-height: 1.5; }
  #|caption { text-align: left; font-weight: 700; padding-bottom: 0.625rem; }
  #|th, td { text-align: left; vertical-align: top; padding: 0.625rem 1.25rem 0.625rem 0; border-bottom: 1px solid var(--ev-line); }
  #|thead th { font-size: 0.875rem; border-bottom: 2px solid var(--ev-forest); vertical-align: bottom; }
  #|.ev-section > .ev-compare-figure + * { margin-top: 2.5rem; }
  #|.ev-compare-table { width: 100%; }
  #|.ev-compare-table th, .ev-compare-table td { padding: 0.75rem 1rem; }
  #|.ev-compare-table th:first-child { padding-left: 0; }
  #|.ev-compare-table .ev-col-verdict { background: var(--ev-teal-tint); }
  #|.ev-compare-table thead .ev-col-verdict { background: var(--ev-teal); color: #ffffff; border-bottom-color: var(--ev-teal); }
  #|.ev-verdict-badge { display: block; font-weight: 400; }
  #|.ev-rating-cell { display: grid; grid-template-columns: auto 1fr; align-items: center; gap: 0 0.5rem; white-space: nowrap; }
  #|.ev-pips { display: block; }
  #|.ev-weak-badge { grid-column: 1 / -1; }
  #|.ev-pip-on { fill: var(--ev-forest); }
  #|.ev-pip-off { fill: none; stroke: var(--ev-line-strong); }
  #|.ev-pip-unknown { fill: none; stroke: var(--ev-ochre); stroke-dasharray: 2 2; }
  #|.ev-compare-table td.ev-cell-weak { background: var(--ev-ochre-tint); color: var(--ev-ochre); font-weight: 700; }
  #|.ev-audit-notice { margin-top: 0.75rem; max-width: 45rem; font-size: 0.9375rem; line-height: 1.6; color: var(--ev-ochre); }
  #|.ev-md-table { min-width: 24rem; }
  #|.ev-ref-table { width: 100%; }
  #|.ev-ref-table th:last-child, .ev-ref-table td:last-child { width: 100%; padding-right: 0; }
  #|.ev-ref-table th[scope="row"] { font-family: var(--ev-mono); white-space: nowrap; }
  #|.ev-ref-table td:nth-child(2) { white-space: nowrap; }
  #|.ev-ref-table tr:target > * { background: var(--ev-teal-tint); }
  #|/* Figures: words are HTML, SVG only draws lines and areas. */
  #|.ev-figure { container-type: inline-size; padding: 1.25rem 0 0; }
  #|.ev-section > .ev-figure, .ev-section > .ev-figure + * { margin-top: 2rem; }
  #|.ev-figure-caption { font-weight: 700; line-height: 1.5; margin-bottom: 1rem; }
  #|.ev-figure-unit { font-weight: 400; color: var(--ev-ink-2); }
  #|.ev-track { display: grid; gap: 0 1.25rem; }
  #|.ev-stage { --ev-tone: var(--ev-forest); position: relative; padding: 0 0 1.25rem 2rem; }
  #|.ev-stage-reversible { --ev-tone: var(--ev-teal); }
  #|.ev-stage-gate { --ev-tone: var(--ev-ochre); }
  #|.ev-stage-irreversible { --ev-tone: var(--ev-crimson); }
  #|.ev-stage::before { content: ""; position: absolute; left: 0.4375rem; top: 0.875rem; bottom: -0.875rem; border-left: 2px solid var(--ev-tone); }
  #|.ev-stage:last-child::before, .ev-stage-nolink::before { content: none; }
  #|.ev-stage::after { content: ""; position: absolute; left: 0; top: 0.375rem; width: 1rem; height: 1rem; background: var(--ev-paper); border: 3px solid var(--ev-tone); border-radius: 50%; }
  #|.ev-stage-kind-gate::after { border-radius: 0; transform: rotate(45deg) scale(0.85); background: var(--ev-tone); }
  #|.ev-stage-kind-end::after, .ev-stage-irreversible::after { background: var(--ev-tone); }
  #|.ev-stage-zone { font-size: 0.8125rem; line-height: 1.75rem; color: var(--ev-tone); }
  #|.ev-stage-zone:empty { display: none; }
  #|.ev-stage-label { font-weight: 700; line-height: 1.5; }
  #|.ev-stage-note { font-size: 0.875rem; line-height: 1.55; margin-top: 0.125rem; }
  #|.ev-stage-lane { font-size: 0.8125rem; line-height: 1.55; color: var(--ev-ink-2); }
  #|.ev-stage-next { font-size: 0.8125rem; line-height: 1.55; color: var(--ev-ink-2); margin-top: 0.25rem; }
  #|@container (min-width: 46rem) {
  #|  .ev-track-2 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  #|  .ev-track-3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }
  #|  .ev-track-4 { grid-template-columns: repeat(4, minmax(0, 1fr)); }
  #|  .ev-track-5 { grid-template-columns: repeat(5, minmax(0, 1fr)); }
  #|  .ev-track-6 { grid-template-columns: repeat(6, minmax(0, 1fr)); }
  #|  .ev-track-row > .ev-stage { padding: 1.75rem 0 0; }
  #|  .ev-track-row > .ev-stage::before { left: 1rem; right: -1.25rem; top: 0.4375rem; bottom: auto; border-left: 0; border-top: 2px solid var(--ev-tone); }
  #|  .ev-track-row > .ev-stage::after { top: 0; }
  #|  .ev-track-row .ev-stage-zone:empty { display: block; min-height: 1.75rem; }
  #|}
  #|.ev-metric-bar { display: block; width: 100%; height: 1.25rem; }
  #|.ev-metric-stack { display: block; width: 100%; height: 2rem; margin-bottom: 0.5rem; }
  #|.ev-metric-track { fill: var(--ev-paper-2); }
  #|.ev-metric-seg-ok { fill: var(--ev-teal); background: var(--ev-teal); }
  #|.ev-metric-seg-accent { fill: var(--ev-forest-2); background: var(--ev-forest-2); }
  #|.ev-metric-seg-warn { fill: var(--ev-ochre); background: var(--ev-ochre); }
  #|.ev-metric-seg-danger { fill: var(--ev-crimson); background: var(--ev-crimson); }
  #|.ev-metric-seg-neutral { fill: var(--ev-sage); background: var(--ev-sage); }
  #|.ev-metric-threshold { stroke: var(--ev-crimson); stroke-width: 2px; stroke-dasharray: 4 3; vector-effect: non-scaling-stroke; }
  #|.ev-metric-table { width: 100%; }
  #|.ev-metric-table td, .ev-metric-table th { padding: 0.4375rem 1.25rem 0.4375rem 0; vertical-align: middle; font-weight: 400; }
  #|.ev-metric-table th { width: 14rem; }
  #|.ev-metric-table .ev-metric-num { width: 1%; padding-right: 0; padding-left: 1.25rem; text-align: right; white-space: nowrap; font-weight: 700; }
  #|.ev-metric-table .ev-metric-pct { font-weight: 400; color: var(--ev-ink-2); }
  #|.ev-metric-note { display: block; font-size: 0.8125rem; color: var(--ev-ink-2); }
  #|.ev-metric-table th:has(> .ev-metric-swatch) { padding-left: 1.375rem; }
  #|.ev-metric-swatch { display: inline-block; width: 0.75rem; height: 0.75rem; margin: 0 0.625rem 0 -1.375rem; }
  #|.ev-metric-limit { margin-top: 0.625rem; font-size: 0.875rem; color: var(--ev-crimson); }
  #|.ev-svg-scroll { overflow-x: auto; }
  #|.ev-tree-svg { display: block; }
  #|.ev-tree-edge { stroke: var(--ev-line-strong); stroke-width: 1.5; fill: none; }
  #|.ev-tree-box { fill: var(--ev-paper); stroke: var(--ev-line-strong); stroke-width: 1.5; }
  #|.ev-tree-node-root .ev-tree-box { stroke: var(--ev-forest); stroke-width: 2; }
  #|.ev-tree-box-label { fill: var(--ev-ink); font: 600 13px var(--ev-sans); text-anchor: middle; }
  #|.ev-tree-box-note { fill: var(--ev-ink-2); font: 400 12px var(--ev-sans); text-anchor: middle; }
  #|
  #|.ev-tree-label { font-weight: 600; }
  #|.ev-tree-note { font-size: 0.875rem; color: var(--ev-ink-2); }
  #|.ev-flat-list { border-bottom: 1px solid var(--ev-line); }
  #|.ev-flat-item { display: grid; grid-template-columns: 14rem minmax(0, 1fr); gap: 0 2rem; padding: 0.625rem 0; border-top: 1px solid var(--ev-line); }
  #|.ev-tree-ortho-item { position: relative; padding: 0.375rem 0 0 1.75rem; }
  #|.ev-tree-ortho-item::before { content: ""; position: absolute; left: 0.25rem; top: 0; bottom: 0; border-left: 2px solid var(--ev-line-strong); }
  #|.ev-tree-ortho-item:last-child::before { bottom: auto; height: 1.25rem; }
  #|.ev-tree-ortho-item::after { content: ""; position: absolute; left: 0.25rem; top: 1.25rem; width: 1rem; border-top: 2px solid var(--ev-line-strong); }
  #|.ev-tree-ortho-node { display: flex; flex-wrap: wrap; align-items: baseline; gap: 0 0.75rem; }
  #|
  #|.ev-foot { margin-top: 4.5rem; padding-top: 0.875rem; border-top: 1px solid var(--ev-line); font-size: 0.875rem; color: var(--ev-ink-2); }
  #|
  #|@media (max-width: 68rem) {
  #|  .ev-lineage { grid-template-columns: minmax(0, 1fr); }
  #|  .ev-node, .ev-in, .ev-out { grid-column: 1; grid-row: auto; }
  #|  .ev-node { min-height: 0; gap: 1.5rem; padding: 1.5rem var(--ev-edge) 1.75rem; }
  #|  .ev-is-proposed .ev-node, .ev-is-other .ev-node { border-left: 0; border-right: 0; }
  #|  .ev-in { flex-direction: row; flex-wrap: wrap; justify-content: flex-start; gap: 0.75rem 2.5rem; padding: 1.25rem var(--ev-edge) 0; }
  #|  .ev-edge { padding: 0; }
  #|  .ev-edge-list { display: flex; flex-wrap: wrap; gap: 0 1.25rem; }
  #|  .ev-edge-list > li { min-height: 2.75rem; }
  #|  .ev-edge-id { padding: 0.5rem 0; }
  #|  .ev-edge-list::after, .ev-edge-list > li::before, .ev-edge-list > li::after { content: none; }
  #|  .ev-edge-depends .ev-edge-id { border-bottom: 2px solid var(--ev-teal); }
  #|  .ev-edge-supersedes .ev-edge-id { border-bottom: 2px dashed var(--ev-crimson); }
  #|  .ev-out { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 18rem), 1fr)); gap: 1.25rem 2.5rem; padding: 1.25rem var(--ev-edge) 0; }
  #|  .ev-open { padding-left: 0; }
  #|  .ev-open::before { content: none; }
  #|  .ev-open-title { border-top: 2px dashed currentColor; padding-top: 0.5rem; }
  #|  .ev-body { grid-template-columns: minmax(0, 1fr); gap: 2rem; padding-top: 2rem; }
  #|  .ev-index { position: static; max-height: none; border-top: 1px solid var(--ev-line); padding-top: 0.5rem; }
  #|  .ev-index > ol { display: flex; flex-wrap: wrap; gap: 0 1.5rem; }
  #|  .ev-index-link { min-height: 2.75rem; align-items: center; text-decoration: underline; }
  #|  .ev-index-more { display: none; }
  #|}
  #|@media (max-width: 42rem) {
  #|  .ev-open-text { -webkit-line-clamp: 1; }
  #|  .ev-open-link { padding: 0.75rem 0; }
  #|  :root { --ev-edge: 1.25rem; }
  #|  .ev-section + .ev-section { margin-top: 3.5rem; }
  #|  .ev-ledger { grid-template-columns: minmax(0, 1fr); gap: 2rem; }
  #|  .ev-lead-row { grid-template-columns: minmax(0, 1fr); gap: 0.25rem; }
  #|  .ev-option { grid-template-columns: minmax(0, 1fr); gap: 0.5rem; }
  #|  .ev-clause > a { grid-template-columns: 2.25rem minmax(0, 1fr); min-height: 2.75rem; }
  #|  .ev-options-sub .ev-option, .ev-flat-item { grid-template-columns: minmax(0, 1fr); }
  #|  .ev-compare-table { min-width: 38rem; }
  #|  .ev-compare-table th:first-child { position: sticky; left: 0; width: 7.5rem; padding-right: 0.75rem; background: var(--ev-paper); }
  #|}
  #|@container (max-width: 34rem) {
  #|  .ev-metric-bars, .ev-metric-bars > tbody { display: block; }
  #|  .ev-metric-bars tr { display: grid; grid-template-columns: minmax(0, 1fr) auto; padding: 0.5rem 0; border-bottom: 1px solid var(--ev-line); }
  #|  .ev-metric-bars th, .ev-metric-bars td { display: block; width: auto; padding: 0; border: 0; }
  #|  .ev-metric-bars .ev-metric-cell { grid-column: 1 / -1; grid-row: 2; padding-top: 0.25rem; }
  #|}
  #|@media (prefers-reduced-motion: no-preference) {
  #|  html { scroll-behavior: smooth; }
  #|}
  #|@media (prefers-reduced-motion: reduce) {
  #|  html { scroll-behavior: auto; }
  #|}
  #|@media (forced-colors: active) {
  #|  .ev-node { border: 2px solid CanvasText; }
  #|  .ev-is-proposed .ev-node { border-style: dashed; }
  #|  .ev-compare-table .ev-col-verdict { border-left: 3px solid Highlight; border-right: 3px solid Highlight; }
  #|  .ev-compare-table td.ev-cell-weak { outline: 2px solid Mark; outline-offset: -2px; }
  #|  .ev-stage::after { background: Canvas; border-color: CanvasText; }
  #|  .ev-stage-kind-gate::after, .ev-stage-kind-end::after, .ev-stage-irreversible::after { background: CanvasText; }
  #|  .ev-pip-on, .ev-metric-stack rect, .ev-metric-bar rect { fill: CanvasText; stroke: Canvas; }
  #|  .ev-pip-off, .ev-pip-unknown, .ev-metric-bar .ev-metric-track, .ev-tree-box { fill: Canvas; stroke: CanvasText; }
  #|  .ev-tree-edge, .ev-metric-threshold { stroke: CanvasText; }
  #|  .ev-tree-box-label, .ev-tree-box-note { fill: CanvasText; }
  #|  .ev-metric-swatch { forced-color-adjust: none; }
  #|}
  #|@media print {
  #|  @page { margin: 16mm 14mm; }
  #|  body { font-size: 10.5pt; line-height: 1.6; }
  #|  .ev-page { max-width: none; }
  #|  .ev-lineage { display: block; }
  #|  .ev-node, .ev-is-inactive .ev-node { display: block; min-height: 0; padding: 0 0 4mm; background: none; color: #000000; border: 0; border-bottom: 2px solid #000000; }
  #|  .ev-is-proposed .ev-node { border: 0; border-bottom: 2px dashed #000000; }
  #|  .ev-node > * + *, .ev-title + .ev-choice, .ev-choice + .ev-choice { margin-top: 2mm; }
  #|  .ev-state-word, .ev-id, .ev-is-inactive .ev-state-word { color: #000000; }
  #|  .ev-record { color: var(--ev-ink-2); }
  #|  .ev-title { font-size: 20pt; line-height: 1.3; }
  #|  .ev-in { display: flex; flex-direction: row; gap: 10mm; padding: 3mm 0 0; }
  #|  .ev-edge { padding: 0; }
  #|  .ev-edge-list { display: flex; flex-wrap: wrap; gap: 0 4mm; }
  #|  .ev-edge-list > li { min-height: 0; }
  #|  .ev-edge-list::after, .ev-edge-list > li::before, .ev-edge-list > li::after { content: none; }
  #|  .ev-out { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 3mm 10mm; padding: 3mm 0 0; }
  #|  .ev-open { padding: 0; }
  #|  .ev-open::before { content: none; }
  #|  .ev-open-text { display: block; }
  #|  .ev-body { display: block; padding: 6mm 0 0; }
  #|  .ev-index { display: none; }
  #|  .ev-section + .ev-section { margin-top: 8mm; }
  #|  .ev-section-title, .ev-heading, .ev-entry-title, .ev-figure-caption { break-after: avoid; }
  #|  .ev-option, .ev-lead-row, .ev-entry, .ev-stage, .ev-figure, tr { break-inside: avoid; }
  #|  .ev-code-block { background: none; color: #000000; border: 1px solid var(--ev-line-strong); white-space: pre-wrap; }
  #|  .ev-table-scroll, .ev-svg-scroll { overflow: visible; }
  #|  .ev-compare-table thead .ev-col-verdict { background: none; color: #000000; border-bottom-color: #000000; }
  #|  .ev-metric-stack, .ev-metric-bar, .ev-metric-swatch, .ev-stage::after, .ev-pips { print-color-adjust: exact; }
  #|  .ev-paragraph, .ev-list, .ev-lede.ev-paragraph { max-width: none; }
  #|}
  #|

///|
/// Returns the fixed, zero-interpolation built-in CSS stylesheet.
pub fn builtin_stylesheet() -> String {
  BUILTIN_CSS
}
