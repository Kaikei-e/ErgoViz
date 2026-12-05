///|
const BUILTIN_CSS : String =
  #|:root {
  #|  color-scheme: light dark;
  #|  --ev-bg: #f8fafc;
  #|  --ev-surface: #ffffff;
  #|  --ev-surface-alt: #f1f5f9;
  #|  --ev-text: #0f172a;
  #|  --ev-text-muted: #475569;
  #|  --ev-border: #cbd5e1;
  #|  --ev-border-strong: #94a3b8;
  #|  --ev-accent: #1d4ed8;
  #|  --ev-accent-soft: #eff6ff;
  #|  --ev-accent-border: #60a5fa;
  #|  --ev-warn-fg: #9a3412;
  #|  --ev-warn-bg: #fff7ed;
  #|  --ev-warn-border: #ea580c;
  #|  --ev-ok-fg: #166534;
  #|  --ev-ok-bg: #f0fdf4;
  #|  --ev-ok-border: #86efac;
  #|  --ev-muted-bg: #e2e8f0;
  #|  --ev-pip-fill: #1e293b;
  #|  --ev-pip-muted: #94a3b8;
  #|  --ev-tree-line: #64748b;
  #|  --ev-tree-fill: #ffffff;
  #|  --ev-tree-root-fill: #eff6ff;
  #|  --ev-font-sans: system-ui, -apple-system, "Segoe UI", "Hiragino Sans", "Yu Gothic UI", "Meiryo", sans-serif;
  #|  --ev-font-mono: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  #|}
  #|
  #|@media (prefers-color-scheme: dark) {
  #|  :root {
  #|    --ev-bg: #0f172a;
  #|    --ev-surface: #1e293b;
  #|    --ev-surface-alt: #162032;
  #|    --ev-text: #f1f5f9;
  #|    --ev-text-muted: #cbd5e1;
  #|    --ev-border: #334155;
  #|    --ev-border-strong: #64748b;
  #|    --ev-accent: #60a5fa;
  #|    --ev-accent-soft: #172554;
  #|    --ev-accent-border: #3b82f6;
  #|    --ev-warn-fg: #fdba74;
  #|    --ev-warn-bg: #431407;
  #|    --ev-warn-border: #f97316;
  #|    --ev-ok-fg: #86efac;
  #|    --ev-ok-bg: #052e16;
  #|    --ev-ok-border: #22c55e;
  #|    --ev-muted-bg: #334155;
  #|    --ev-pip-fill: #e2e8f0;
  #|    --ev-pip-muted: #64748b;
  #|    --ev-tree-line: #94a3b8;
  #|    --ev-tree-fill: #1e293b;
  #|    --ev-tree-root-fill: #172554;
  #|  }
  #|}
  #|
  #|*, *::before, *::after {
  #|  box-sizing: border-box;
  #|}
  #|
  #|body {
  #|  margin: 0;
  #|  background: var(--ev-bg);
  #|  color: var(--ev-text);
  #|  font-family: var(--ev-font-sans);
  #|  line-height: 1.6;
  #|  text-rendering: optimizeLegibility;
  #|}
  #|
  #|:focus-visible {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|.ev-page {
  #|  container-type: inline-size;
  #|  container-name: ev-page;
  #|  max-width: 68rem;
  #|  margin-inline: auto;
  #|  padding: 1.5rem 1.25rem 3rem;
  #|  display: grid;
  #|  gap: 1.5rem;
  #|}
  #|
  #|.ev-header {
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.75rem;
  #|  padding: 1.25rem 1.5rem;
  #|  display: grid;
  #|  gap: 0.75rem;
  #|}
  #|
  #|.ev-meta-bar {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  align-items: center;
  #|  gap: 0.75rem;
  #|  font-size: 0.875rem;
  #|}
  #|
  #|.ev-badge-status {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  padding: 0.15rem 0.65rem;
  #|  border-radius: 999px;
  #|  border: 1px solid var(--ev-border-strong);
  #|  font-weight: 700;
  #|  letter-spacing: 0.04em;
  #|  text-transform: uppercase;
  #|  font-size: 0.75rem;
  #|}
  #|
  #|.ev-status-proposed {
  #|  background: var(--ev-accent-soft);
  #|  color: var(--ev-accent);
  #|  border-color: var(--ev-accent-border);
  #|}
  #|
  #|.ev-status-accepted {
  #|  background: var(--ev-ok-bg);
  #|  color: var(--ev-ok-fg);
  #|  border-color: var(--ev-ok-border);
  #|}
  #|
  #|.ev-status-superseded,
  #|.ev-status-withdrawn {
  #|  background: var(--ev-muted-bg);
  #|  color: var(--ev-text-muted);
  #|  border-color: var(--ev-border-strong);
  #|}
  #|
  #|.ev-status-custom {
  #|  background: var(--ev-surface-alt);
  #|  color: var(--ev-text);
  #|  border-color: var(--ev-border-strong);
  #|}
  #|
  #|.ev-date {
  #|  color: var(--ev-text-muted);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.85rem;
  #|}
  #|
  #|.ev-title {
  #|  margin: 0;
  #|  font-size: 1.6rem;
  #|  line-height: 1.3;
  #|  letter-spacing: -0.01em;
  #|}
  #|
  #|.ev-meta-groups {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.5rem 1.25rem;
  #|  align-items: center;
  #|}
  #|
  #|.ev-chip-group {
  #|  display: inline-flex;
  #|  flex-wrap: wrap;
  #|  align-items: center;
  #|  gap: 0.35rem;
  #|}
  #|
  #|.ev-chip-label {
  #|  font-size: 0.75rem;
  #|  font-weight: 600;
  #|  color: var(--ev-text-muted);
  #|  text-transform: uppercase;
  #|  letter-spacing: 0.04em;
  #|  margin-inline-end: 0.15rem;
  #|}
  #|
  #|.ev-chip {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  padding: 0.1rem 0.5rem;
  #|  border-radius: 0.375rem;
  #|  font-size: 0.8rem;
  #|  border: 1px solid var(--ev-border);
  #|  background: var(--ev-surface-alt);
  #|  color: var(--ev-text);
  #|}
  #|
  #|.ev-chip-ref,
  #|.ev-adr-ref {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.82rem;
  #|  padding: 0.08rem 0.4rem;
  #|  border-radius: 0.3rem;
  #|  background: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-main {
  #|  display: grid;
  #|  gap: 1.5rem;
  #|}
  #|
  #|.ev-tldr {
  #|  display: grid;
  #|  gap: 1.25rem;
  #|}
  #|
  #|.ev-tldr-grid {
  #|  display: grid;
  #|  gap: 1rem;
  #|  grid-template-columns: 1fr;
  #|}
  #|
  #|.ev-tldr-grid:has(.ev-revisit-card) {
  #|  grid-template-columns: repeat(2, minmax(0, 1fr));
  #|}
  #|
  #|.ev-card {
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.75rem;
  #|  padding: 1rem 1.25rem;
  #|  display: grid;
  #|  grid-template-rows: auto 1fr;
  #|  gap: 0.65rem;
  #|}
  #|
  #|.ev-tldr-grid:has(.ev-revisit-card) .ev-card {
  #|  grid-template-rows: subgrid;
  #|  grid-row: span 2;
  #|}
  #|
  #|.ev-card-header {
  #|  display: flex;
  #|  align-items: center;
  #|  justify-content: space-between;
  #|  gap: 0.75rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  padding-bottom: 0.45rem;
  #|}
  #|
  #|.ev-card-title {
  #|  margin: 0;
  #|  font-size: 0.95rem;
  #|  font-weight: 700;
  #|  letter-spacing: 0.02em;
  #|  text-transform: uppercase;
  #|}
  #|
  #|.ev-count-badge {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  justify-content: center;
  #|  min-width: 1.65rem;
  #|  padding: 0.1rem 0.5rem;
  #|  border-radius: 999px;
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.8rem;
  #|  font-weight: 700;
  #|  background: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border-strong);
  #|}
  #|
  #|.ev-unknowns-active {
  #|  background: var(--ev-warn-bg);
  #|  border-color: var(--ev-warn-border);
  #|  border-inline-start-width: 4px;
  #|}
  #|
  #|.ev-unknowns-active .ev-card-title,
  #|.ev-unknowns-active .ev-count-badge {
  #|  color: var(--ev-warn-fg);
  #|  border-color: var(--ev-warn-border);
  #|}
  #|
  #|.ev-unknowns-clear {
  #|  background: var(--ev-surface);
  #|  border-color: var(--ev-border);
  #|}
  #|
  #|.ev-unknown-cells-note {
  #|  margin: 0.5rem 0 0;
  #|  font-size: 0.875rem;
  #|  font-weight: 600;
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-empty-notice {
  #|  margin: 0;
  #|  color: var(--ev-text-muted);
  #|  font-size: 0.9rem;
  #|}
  #|
  #|.ev-tldr-compares {
  #|  display: grid;
  #|  gap: 1.25rem;
  #|}
  #|
  #|.ev-compare-figure {
  #|  container-type: inline-size;
  #|  margin: 0;
  #|  display: grid;
  #|  gap: 0;
  #|}
  #|
  #|.ev-table-scroll {
  #|  overflow-x: auto;
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.75rem;
  #|}
  #|
  #|.ev-compare-figure:has(.ev-audit-notice) .ev-table-scroll {
  #|  border-bottom-left-radius: 0;
  #|  border-bottom-right-radius: 0;
  #|}
  #|
  #|.ev-compare-table {
  #|  width: 100%;
  #|  border-collapse: collapse;
  #|  font-size: 0.92rem;
  #|}
  #|
  #|.ev-compare-caption {
  #|  caption-side: top;
  #|  text-align: left;
  #|  padding: 0.75rem 1rem;
  #|  font-weight: 700;
  #|  font-size: 0.95rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  background: var(--ev-surface-alt);
  #|}
  #|
  #|.ev-compare-table th,
  #|.ev-compare-table td {
  #|  padding: 0.65rem 0.9rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  border-inline-end: 1px solid var(--ev-border);
  #|  vertical-align: middle;
  #|  text-align: left;
  #|}
  #|
  #|.ev-compare-table th:last-child,
  #|.ev-compare-table td:last-child {
  #|  border-inline-end: 0;
  #|}
  #|
  #|.ev-compare-table tbody tr:last-child th,
  #|.ev-compare-table tbody tr:last-child td {
  #|  border-bottom: 0;
  #|}
  #|
  #|.ev-col-criterion,
  #|.ev-row-criterion {
  #|  font-weight: 600;
  #|  background: var(--ev-surface-alt);
  #|  min-width: 10rem;
  #|}
  #|
  #|.ev-col-option {
  #|  font-weight: 700;
  #|  vertical-align: top;
  #|}
  #|
  #|.ev-option-label {
  #|  display: block;
  #|}
  #|
  #|.ev-col-verdict {
  #|  background: var(--ev-accent-soft);
  #|}
  #|
  #|th.ev-col-verdict {
  #|  border-top: 3px solid var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-badge {
  #|  display: inline-block;
  #|  margin-top: 0.3rem;
  #|  padding: 0.1rem 0.45rem;
  #|  border-radius: 999px;
  #|  font-size: 0.7rem;
  #|  font-weight: 700;
  #|  text-transform: uppercase;
  #|  letter-spacing: 0.04em;
  #|  background: var(--ev-accent);
  #|  color: #ffffff;
  #|}
  #|
  #|.ev-rating-cell {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  gap: 0.5rem;
  #|  flex-wrap: wrap;
  #|}
  #|
  #|.ev-pips {
  #|  flex: 0 0 auto;
  #|  display: block;
  #|}
  #|
  #|.ev-pip-on {
  #|  fill: var(--ev-pip-fill);
  #|  stroke: var(--ev-pip-fill);
  #|  stroke-width: 1;
  #|}
  #|
  #|.ev-pip-off {
  #|  fill: transparent;
  #|  stroke: var(--ev-pip-muted);
  #|  stroke-width: 1;
  #|}
  #|
  #|.ev-pip-unknown {
  #|  fill: transparent;
  #|  stroke: var(--ev-warn-fg);
  #|  stroke-width: 1.5;
  #|  stroke-dasharray: 2 2;
  #|}
  #|
  #|.ev-rating-label {
  #|  font-weight: 600;
  #|  font-variant-numeric: tabular-nums;
  #|}
  #|
  #|.ev-cell-weak {
  #|  background: var(--ev-warn-bg);
  #|  box-shadow: inset 3px 0 0 var(--ev-warn-border);
  #|}
  #|
  #|.ev-weak-badge {
  #|  display: inline-block;
  #|  padding: 0.05rem 0.4rem;
  #|  border-radius: 0.25rem;
  #|  font-size: 0.7rem;
  #|  font-weight: 700;
  #|  text-transform: uppercase;
  #|  letter-spacing: 0.03em;
  #|  color: var(--ev-warn-fg);
  #|  border: 1px solid var(--ev-warn-border);
  #|  background: var(--ev-surface);
  #|}
  #|
  #|.ev-audit-notice {
  #|  padding: 0.7rem 1rem;
  #|  background: var(--ev-warn-bg);
  #|  color: var(--ev-warn-fg);
  #|  border: 1px solid var(--ev-warn-border);
  #|  border-top: 0;
  #|  border-inline-start-width: 4px;
  #|  border-bottom-left-radius: 0.75rem;
  #|  border-bottom-right-radius: 0.75rem;
  #|  font-size: 0.875rem;
  #|}
  #|
  #|.ev-compare-ref {
  #|  margin: 0.5rem 0;
  #|  padding: 0.5rem 0.75rem;
  #|  border-inline-start: 3px solid var(--ev-accent-border);
  #|  background: var(--ev-surface-alt);
  #|  color: var(--ev-text-muted);
  #|  font-size: 0.875rem;
  #|}
  #|
  #|.ev-sections {
  #|  display: grid;
  #|  gap: 0.75rem;
  #|}
  #|
  #|.ev-section {
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.75rem;
  #|  overflow: hidden;
  #|}
  #|
  #|.ev-section-summary {
  #|  cursor: pointer;
  #|  padding: 0.85rem 1.25rem;
  #|  font-weight: 700;
  #|  font-size: 1.05rem;
  #|  list-style-position: inside;
  #|  background: var(--ev-surface-alt);
  #|}
  #|
  #|.ev-section-count {
  #|  font-weight: 500;
  #|  font-size: 0.85rem;
  #|  color: var(--ev-text-muted);
  #|}
  #|
  #|.ev-section-body {
  #|  padding: 1rem 1.25rem 1.25rem;
  #|  display: grid;
  #|  gap: 0.75rem;
  #|}
  #|
  #|@supports selector(::details-content) {
  #|  .ev-section::details-content {
  #|    border-top: 1px solid var(--ev-border);
  #|  }
  #|}
  #|
  #|.ev-heading {
  #|  margin: 0.75rem 0 0.25rem;
  #|  line-height: 1.35;
  #|}
  #|
  #|.ev-paragraph {
  #|  margin: 0;
  #|}
  #|
  #|.ev-list {
  #|  margin: 0;
  #|  padding-inline-start: 1.4rem;
  #|  display: grid;
  #|  gap: 0.3rem;
  #|}
  #|
  #|.ev-list li > .ev-list {
  #|  margin-block-start: 0.35rem;
  #|  padding-inline-start: 1.35rem;
  #|}
  #|
  #|.ev-list li > .ev-paragraph,
  #|.ev-list li > .ev-code-block,
  #|.ev-list li > .ev-tree-figure,
  #|.ev-list li > .ev-compare-figure,
  #|.ev-list li > .ev-compare-ref {
  #|  margin-block-start: 0.45rem;
  #|}
  #|
  #|.ev-inline-code {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.875em;
  #|  padding: 0.1rem 0.35rem;
  #|  border-radius: 0.25rem;
  #|  background: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-code-block {
  #|  margin: 0;
  #|  padding: 0.9rem 1rem;
  #|  overflow-x: auto;
  #|  border-radius: 0.5rem;
  #|  background: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.85rem;
  #|  line-height: 1.5;
  #|}
  #|
  #|.ev-md-table {
  #|  width: 100%;
  #|  border-collapse: collapse;
  #|  font-size: 0.9rem;
  #|}
  #|
  #|.ev-md-table th,
  #|.ev-md-table td {
  #|  padding: 0.55rem 0.8rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  border-inline-end: 1px solid var(--ev-border);
  #|  text-align: left;
  #|}
  #|
  #|.ev-md-table th:last-child,
  #|.ev-md-table td:last-child {
  #|  border-inline-end: 0;
  #|}
  #|
  #|.ev-md-table th {
  #|  background: var(--ev-surface-alt);
  #|  font-weight: 700;
  #|}
  #|
  #|.ev-link {
  #|  color: var(--ev-accent);
  #|  text-decoration: underline;
  #|  text-underline-offset: 0.18em;
  #|}
  #|
  #|.ev-blocked-link {
  #|  color: var(--ev-text-muted);
  #|  text-decoration: line-through dotted;
  #|}
  #|
  #|.ev-tree-figure {
  #|  margin: 0;
  #|  padding: 1rem;
  #|  background: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.75rem;
  #|  display: grid;
  #|  gap: 0.75rem;
  #|}
  #|
  #|.ev-tree-caption {
  #|  font-weight: 700;
  #|  font-size: 0.95rem;
  #|}
  #|
  #|.ev-flat-list {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  display: grid;
  #|  gap: 0.5rem;
  #|}
  #|
  #|.ev-flat-item {
  #|  padding: 0.55rem 0.8rem;
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.5rem;
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.35rem 0.75rem;
  #|  align-items: baseline;
  #|}
  #|
  #|.ev-tree-label {
  #|  font-weight: 600;
  #|}
  #|
  #|.ev-tree-note {
  #|  color: var(--ev-text-muted);
  #|  font-size: 0.85rem;
  #|}
  #|
  #|.ev-svg-scroll {
  #|  overflow-x: auto;
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.5rem;
  #|  padding: 0.5rem;
  #|}
  #|
  #|.ev-tree-svg {
  #|  display: block;
  #|  margin-inline: auto;
  #|  max-width: 100%;
  #|  height: auto;
  #|}
  #|
  #|.ev-tree-edge {
  #|  stroke: var(--ev-tree-line);
  #|  stroke-width: 1.5;
  #|  fill: none;
  #|}
  #|
  #|.ev-tree-box {
  #|  fill: var(--ev-tree-fill);
  #|  stroke: var(--ev-border-strong);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-tree-node-root .ev-tree-box {
  #|  fill: var(--ev-tree-root-fill);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-tree-box-label {
  #|  fill: var(--ev-text);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 13px;
  #|  font-weight: 600;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-tree-box-note {
  #|  fill: var(--ev-text-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-tree-ortho,
  #|.ev-tree-ortho ul {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding-inline-start: 1.25rem;
  #|}
  #|
  #|.ev-tree-ortho {
  #|  padding-inline-start: 0.5rem;
  #|}
  #|
  #|.ev-tree-ortho-item {
  #|  position: relative;
  #|  padding-top: 0.45rem;
  #|  padding-inline-start: 1rem;
  #|}
  #|
  #|.ev-tree-ortho-item::before {
  #|  content: "";
  #|  position: absolute;
  #|  top: 0;
  #|  inset-inline-start: 0;
  #|  width: 0.85rem;
  #|  height: 1.15rem;
  #|  border-inline-start: 2px solid var(--ev-tree-line);
  #|  border-bottom: 2px solid var(--ev-tree-line);
  #|}
  #|
  #|.ev-tree-ortho-item::after {
  #|  content: "";
  #|  position: absolute;
  #|  top: 1.15rem;
  #|  bottom: 0;
  #|  inset-inline-start: 0;
  #|  border-inline-start: 2px solid var(--ev-tree-line);
  #|}
  #|
  #|.ev-tree-ortho-item:last-child::after {
  #|  display: none;
  #|}
  #|
  #|.ev-tree-ortho-node {
  #|  display: inline-flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.25rem 0.65rem;
  #|  align-items: baseline;
  #|  padding: 0.4rem 0.7rem;
  #|  background: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 0.45rem;
  #|  max-width: 100%;
  #|}
  #|
  #|@container ev-page (max-width: 44rem) {
  #|  .ev-tldr-grid:has(.ev-revisit-card) {
  #|    grid-template-columns: 1fr;
  #|  }
  #|  .ev-tldr-grid:has(.ev-revisit-card) .ev-card {
  #|    grid-template-rows: auto 1fr;
  #|    grid-row: auto;
  #|  }
  #|}
  #|
  #|@container (max-width: 36rem) {
  #|  .ev-compare-table th,
  #|  .ev-compare-table td {
  #|    padding: 0.5rem 0.6rem;
  #|    font-size: 0.85rem;
  #|  }
  #|}
  #|
  #|@media (forced-colors: active) {
  #|  .ev-header,
  #|  .ev-card,
  #|  .ev-table-scroll,
  #|  .ev-section,
  #|  .ev-tree-figure,
  #|  .ev-tree-ortho-node,
  #|  .ev-flat-item,
  #|  .ev-chip {
  #|    border-color: ButtonBorder;
  #|  }
  #|  th.ev-col-verdict {
  #|    border-top-color: Highlight;
  #|  }
  #|  .ev-verdict-badge {
  #|    background: Highlight;
  #|    color: HighlightText;
  #|  }
  #|  .ev-cell-weak,
  #|  .ev-unknowns-active,
  #|  .ev-audit-notice {
  #|    border-color: Mark;
  #|  }
  #|  .ev-pip-on {
  #|    fill: CanvasText;
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-pip-off {
  #|    fill: Canvas;
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-pip-unknown {
  #|    fill: Canvas;
  #|    stroke: Highlight;
  #|  }
  #|  .ev-tree-box {
  #|    fill: Canvas;
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-tree-edge {
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-tree-box-label,
  #|  .ev-tree-box-note {
  #|    fill: CanvasText;
  #|  }
  #|}
  #|
  #|@media print {
  #|  body {
  #|    background: #ffffff;
  #|    color: #000000;
  #|  }
  #|  .ev-page {
  #|    max-width: none;
  #|    padding: 0;
  #|  }
  #|  .ev-card,
  #|  .ev-compare-figure,
  #|  .ev-tree-figure {
  #|    break-inside: avoid;
  #|  }
  #|  .ev-table-scroll,
  #|  .ev-svg-scroll {
  #|    overflow: visible;
  #|  }
  #|}
  #|

///|
/// Returns the fixed, zero-interpolation built-in CSS stylesheet.
pub fn builtin_stylesheet() -> String {
  BUILTIN_CSS
}
