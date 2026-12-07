///|
const BUILTIN_CSS : String =
  #|:root {
  #|  color-scheme: light;
  #|  --ev-forest-deep: #0d2621;
  #|  --ev-forest-chrome: #13352e;
  #|  --ev-forest-hover: #1b463d;
  #|  --ev-forest-rule: rgba(230, 240, 236, 0.14);
  #|  --ev-ink-on-dark: #f2f7f5;
  #|  --ev-ink-on-dark-muted: #adc5bc;
  #|  --ev-accent-bright: #5eead4;
  #|  --ev-bg: #eef2f0;
  #|  --ev-surface: #ffffff;
  #|  --ev-surface-alt: #f5f8f6;
  #|  --ev-ink: #111c19;
  #|  --ev-ink-muted: #42544f;
  #|  --ev-border: #d4ded9;
  #|  --ev-border-strong: #8fa39b;
  #|  --ev-ref-stroke: #5b6f68;
  #|  --ev-rule-strong: #0d2621;
  #|  --ev-accent: #0f766e;
  #|  --ev-accent-hover: #0b5d57;
  #|  --ev-accent-soft: #eef8f5;
  #|  --ev-accent-border: #0f766e;
  #|  --ev-accent-on-solid: #ffffff;
  #|  --ev-ok-fg: #0f766e;
  #|  --ev-ok-bg: #eef8f5;
  #|  --ev-ok-border: #0f766e;
  #|  --ev-warn-fg: #b45309;
  #|  --ev-warn-accent: #b45309;
  #|  --ev-warn-bg: #fef7e8;
  #|  --ev-warn-bg-strong: #fef7e8;
  #|  --ev-warn-border: #b45309;
  #|  --ev-danger-fg: #be123c;
  #|  --ev-danger-bg: #fdf2f4;
  #|  --ev-danger-border: #be123c;
  #|  --ev-bar-ok: #0f766e;
  #|  --ev-bar-accent: #13352e;
  #|  --ev-bar-warn: #b45309;
  #|  --ev-bar-danger: #be123c;
  #|  --ev-bar-neutral: #5b6f68;
  #|  --ev-track-bg: #dce5e1;
  #|  --ev-pip-fill: #0d2621;
  #|  --ev-pip-muted: #8fa39b;
  #|  --ev-tree-line: #5b6f68;
  #|  --ev-zone-rev-fill: #f2faf7;
  #|  --ev-zone-rev-stroke: #cde3da;
  #|  --ev-zone-gate-fill: #fef9ec;
  #|  --ev-zone-irrev-fill: #fdf3f5;
  #|  --ev-zone-irrev-stroke: #f0cbd3;
  #|  --ev-code-bg: #0d2621;
  #|  --ev-code-fg: #f2f7f5;
  #|  --ev-code-border: rgba(230, 240, 236, 0.14);
  #|  --ev-switch-off: #b7c7c1;
  #|  --ev-font-sans: "Hiragino Kaku Gothic ProN", "Hiragino Sans", "BIZ UDPGothic", "Noto Sans JP", "Yu Gothic UI", system-ui, -apple-system, sans-serif;
  #|  --ev-font-mono: ui-monospace, "SFMono-Regular", "Cascadia Mono", "Menlo", "Consolas", monospace;
  #|  --ev-text-heading: 1.125rem;
  #|  --ev-text-body: 0.9375rem;
  #|  --ev-text-sm: 0.8125rem;
  #|  --ev-ease-out: cubic-bezier(0.22, 1, 0.36, 1);
  #|  --ev-max-width: 1120px;
  #|}
  #|
  #|*, *::before, *::after {
  #|  box-sizing: border-box;
  #|}
  #|
  #|html {
  #|  background-color: var(--ev-bg);
  #|  color: var(--ev-ink);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 16px;
  #|  line-height: 1.65;
  #|  -webkit-text-size-adjust: 100%;
  #|}
  #|
  #|body {
  #|  margin: 0;
  #|  min-height: 100vh;
  #|  background-color: var(--ev-bg);
  #|  color: var(--ev-ink);
  #|  font-size: var(--ev-text-body);
  #|  font-variant-numeric: tabular-nums;
  #|  text-rendering: optimizeLegibility;
  #|}
  #|
  #|:focus-visible {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|.ev-console {
  #|  position: relative;
  #|  min-height: 100vh;
  #|  display: flex;
  #|  flex-direction: column;
  #|}
  #|
  #|.ev-lens-input,
  #|.ev-spotlight-input {
  #|  position: absolute;
  #|  width: 1px;
  #|  height: 1px;
  #|  margin: -1px;
  #|  padding: 0;
  #|  overflow: hidden;
  #|  clip-path: inset(50%);
  #|  white-space: nowrap;
  #|  border: 0;
  #|}
  #|
  #|.ev-header {
  #|  background-color: var(--ev-forest-deep);
  #|  color: var(--ev-ink-on-dark);
  #|}
  #|
  #|.ev-header-inner {
  #|  max-width: var(--ev-max-width);
  #|  margin-inline: auto;
  #|  padding: 1.5rem 1.5rem 1.05rem;
  #|  display: grid;
  #|  gap: 0.6rem;
  #|}
  #|
  #|.ev-title {
  #|  margin: 0;
  #|  font-size: clamp(1.375rem, 2.2vw, 1.75rem);
  #|  font-weight: 700;
  #|  line-height: 1.32;
  #|  letter-spacing: -0.025em;
  #|  color: var(--ev-ink-on-dark);
  #|  max-width: 60ch;
  #|}
  #|
  #|.ev-meta-bar {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  align-items: center;
  #|  gap: 0.35rem 0.5rem;
  #|  font-size: var(--ev-text-sm);
  #|  line-height: 1.55;
  #|  color: var(--ev-ink-on-dark-muted);
  #|}
  #|
  #|.ev-badge-status {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  padding: 0.1rem 0.55rem;
  #|  border-radius: 3px;
  #|  border: 1px solid var(--ev-forest-rule);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  line-height: 1.35;
  #|}
  #|
  #|.ev-status-proposed {
  #|  background-color: var(--ev-forest-chrome);
  #|  color: var(--ev-ink-on-dark);
  #|  border-color: rgba(230, 240, 236, 0.28);
  #|}
  #|
  #|.ev-status-accepted {
  #|  background-color: var(--ev-forest-chrome);
  #|  color: var(--ev-accent-bright);
  #|  border-color: rgba(94, 234, 212, 0.38);
  #|}
  #|
  #|.ev-status-superseded,
  #|.ev-status-withdrawn {
  #|  background-color: var(--ev-forest-chrome);
  #|  color: var(--ev-ink-on-dark-muted);
  #|  border-color: rgba(230, 240, 236, 0.18);
  #|}
  #|
  #|.ev-status-custom {
  #|  background-color: var(--ev-forest-chrome);
  #|  color: var(--ev-ink-on-dark);
  #|  border-color: rgba(230, 240, 236, 0.28);
  #|}
  #|
  #|.ev-date {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-on-dark);
  #|}
  #|
  #|.ev-meta-sep {
  #|  color: var(--ev-ink-on-dark-muted);
  #|  opacity: 0.55;
  #|  margin-inline: 0.1rem;
  #|}
  #|
  #|.ev-chip-group {
  #|  display: inline;
  #|  color: var(--ev-ink-on-dark-muted);
  #|}
  #|
  #|.ev-chip-label {
  #|  color: var(--ev-ink-on-dark-muted);
  #|  font-weight: 600;
  #|}
  #|
  #|.ev-chip {
  #|  color: var(--ev-ink-on-dark);
  #|}
  #|
  #|.ev-chip-ref {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-accent-bright);
  #|}
  #|
  #|.ev-chip-supersedes {
  #|  color: #fda4af;
  #|}
  #|
  #|.ev-meta-more {
  #|  display: inline-block;
  #|  max-width: 100%;
  #|  vertical-align: top;
  #|  color: var(--ev-ink-on-dark-muted);
  #|}
  #|
  #|.ev-meta-more > summary {
  #|  cursor: pointer;
  #|  color: var(--ev-ink-on-dark-muted);
  #|  font-weight: 600;
  #|  transition: color 160ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-meta-more > summary:hover {
  #|  color: var(--ev-ink-on-dark);
  #|}
  #|
  #|.ev-meta-more[open] > .ev-chip-group {
  #|  display: block;
  #|  padding-top: 0.25rem;
  #|}
  #|
  #|.ev-telemetry {
  #|  margin: 0;
  #|  padding-top: 0.55rem;
  #|  border-top: 1px solid var(--ev-forest-rule);
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  align-items: center;
  #|  gap: 0.25rem 0.5rem;
  #|  font-size: var(--ev-text-sm);
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-on-dark-muted);
  #|}
  #|
  #|.ev-telemetry strong {
  #|  color: var(--ev-ink-on-dark);
  #|  font-weight: 700;
  #|}
  #|
  #|.ev-lens-bar-wrap {
  #|  background-color: var(--ev-forest-deep);
  #|}
  #|
  #|.ev-lens-bar {
  #|  max-width: var(--ev-max-width);
  #|  margin-inline: auto;
  #|  padding-inline: 1.5rem;
  #|  display: grid;
  #|  grid-auto-flow: column;
  #|  grid-auto-columns: minmax(0, 1fr);
  #|  gap: 2px;
  #|}
  #|
  #|.ev-lens-tab {
  #|  display: flex;
  #|  align-items: center;
  #|  justify-content: center;
  #|  text-align: center;
  #|  padding: 0.72rem 0.75rem;
  #|  background-color: var(--ev-forest-chrome);
  #|  color: var(--ev-ink-on-dark-muted);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  line-height: 1.35;
  #|  cursor: pointer;
  #|  user-select: none;
  #|  border-top: 3px solid transparent;
  #|  border-radius: 4px 4px 0 0;
  #|  transition: background-color 180ms var(--ev-ease-out), color 180ms var(--ev-ease-out), border-color 180ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-lens-tab:hover {
  #|  background-color: var(--ev-forest-hover);
  #|  color: var(--ev-ink-on-dark);
  #|}
  #|
  #|#ev-lens-1:checked ~ .ev-lens-bar-wrap label[for="ev-lens-1"],
  #|#ev-lens-2:checked ~ .ev-lens-bar-wrap label[for="ev-lens-2"],
  #|#ev-lens-3:checked ~ .ev-lens-bar-wrap label[for="ev-lens-3"],
  #|#ev-lens-4:checked ~ .ev-lens-bar-wrap label[for="ev-lens-4"],
  #|#ev-lens-5:checked ~ .ev-lens-bar-wrap label[for="ev-lens-5"] {
  #|  background-color: var(--ev-surface);
  #|  color: var(--ev-ink);
  #|  border-top-color: var(--ev-accent);
  #|}
  #|
  #|#ev-lens-1:focus-visible ~ .ev-lens-bar-wrap label[for="ev-lens-1"],
  #|#ev-lens-2:focus-visible ~ .ev-lens-bar-wrap label[for="ev-lens-2"],
  #|#ev-lens-3:focus-visible ~ .ev-lens-bar-wrap label[for="ev-lens-3"],
  #|#ev-lens-4:focus-visible ~ .ev-lens-bar-wrap label[for="ev-lens-4"],
  #|#ev-lens-5:focus-visible ~ .ev-lens-bar-wrap label[for="ev-lens-5"] {
  #|  outline: 2px solid var(--ev-accent-bright);
  #|  outline-offset: -2px;
  #|}
  #|
  #|.ev-main {
  #|  container-type: inline-size;
  #|  container-name: ev-stage;
  #|  flex: 1 0 auto;
  #|  max-width: var(--ev-max-width);
  #|  width: 100%;
  #|  margin-inline: auto;
  #|  padding: 0 1.5rem 2.5rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-workpane {
  #|  background-color: var(--ev-surface);
  #|  border-inline: 1px solid var(--ev-border);
  #|  border-bottom: 1px solid var(--ev-border);
  #|  border-radius: 0 0 6px 6px;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-panel {
  #|  container-type: inline-size;
  #|  container-name: ev-panel;
  #|  display: none;
  #|  gap: 1.35rem;
  #|  padding: 1.65rem 2rem 2.15rem;
  #|  min-width: 0;
  #|}
  #|
  #|#ev-lens-1:checked ~ .ev-lens-panels .ev-panel-1,
  #|#ev-lens-2:checked ~ .ev-lens-panels .ev-panel-2,
  #|#ev-lens-3:checked ~ .ev-lens-panels .ev-panel-3,
  #|#ev-lens-4:checked ~ .ev-lens-panels .ev-panel-4,
  #|#ev-lens-5:checked ~ .ev-lens-panels .ev-panel-5 {
  #|  display: grid;
  #|  animation: evPanelReveal 180ms var(--ev-ease-out);
  #|}
  #|
  #|@keyframes evPanelReveal {
  #|  from {
  #|    opacity: 0;
  #|    transform: translateY(3px);
  #|  }
  #|  to {
  #|    opacity: 1;
  #|    transform: translateY(0);
  #|  }
  #|}
  #|
  #|.ev-console-expanded .ev-lens-bar-wrap {
  #|  display: none;
  #|}
  #|
  #|.ev-console-expanded .ev-workpane {
  #|  border-top: 2px solid var(--ev-accent);
  #|}
  #|
  #|.ev-console-expanded .ev-panel {
  #|  display: grid;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  animation: none;
  #|}
  #|
  #|.ev-console-expanded .ev-panel:last-child {
  #|  border-bottom: 0;
  #|}
  #|
  #|.ev-panel-heading {
  #|  margin: 0;
  #|  font-size: var(--ev-text-heading);
  #|  font-weight: 700;
  #|  line-height: 1.35;
  #|  letter-spacing: -0.015em;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-panel-note {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-muted);
  #|  max-width: 65ch;
  #|}
  #|
  #|.ev-lens-layout {
  #|  display: grid;
  #|  grid-template-columns: minmax(0, 1fr);
  #|  gap: 1.35rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-lens-main {
  #|  display: grid;
  #|  gap: 1.35rem;
  #|  min-width: 0;
  #|  align-content: start;
  #|}
  #|
  #|.ev-rail {
  #|  display: none;
  #|  position: sticky;
  #|  top: 1rem;
  #|  align-self: start;
  #|  max-height: calc(100vh - 2rem);
  #|  overflow: auto;
  #|  padding-inline-start: 1rem;
  #|  border-inline-start: 1px solid var(--ev-border);
  #|  font-size: var(--ev-text-sm);
  #|  line-height: 1.45;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-rail-title {
  #|  margin: 0 0 0.55rem;
  #|  font-size: 0.75rem;
  #|  font-weight: 700;
  #|  letter-spacing: 0.03em;
  #|  text-transform: uppercase;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-rail-list,
  #|.ev-rail-list ol {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  display: grid;
  #|  gap: 0.32rem;
  #|}
  #|
  #|.ev-rail-list ol {
  #|  margin-top: 0.28rem;
  #|  padding-inline-start: 0.75rem;
  #|  border-inline-start: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-rail-list a {
  #|  display: block;
  #|  color: var(--ev-ink-muted);
  #|  text-decoration: none;
  #|  text-decoration-thickness: 1px;
  #|  text-underline-offset: 0.18em;
  #|  overflow-wrap: anywhere;
  #|  transition: color 160ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-rail-list > li > a {
  #|  font-weight: 600;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-rail-list a:hover,
  #|.ev-rail-list a:focus-visible {
  #|  color: var(--ev-accent);
  #|  text-decoration: underline;
  #|}
  #|
  #|.ev-rail-list a:focus-visible {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|.ev-lens-section-heading,
  #|.ev-heading,
  #|.ev-conseq-summary,
  #|.ev-list > li,
  #|.ev-lead-row,
  #|li.ev-option {
  #|  scroll-margin-top: 1.5rem;
  #|}
  #|
  #|.ev-kpis {
  #|  display: grid;
  #|  grid-template-columns: repeat(auto-fill, minmax(9rem, 1fr));
  #|  gap: 0.65rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-kpi {
  #|  display: grid;
  #|  gap: 0.18rem;
  #|  align-content: start;
  #|  padding: 0.7rem 0.85rem;
  #|  background-color: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-inline-start: 3px solid var(--ev-border-strong);
  #|  border-radius: 4px;
  #|  color: var(--ev-ink);
  #|  text-decoration: none;
  #|  min-width: 0;
  #|}
  #|
  #|label.ev-kpi,
  #|a.ev-kpi {
  #|  cursor: pointer;
  #|  transition: border-color 160ms var(--ev-ease-out), background-color 160ms var(--ev-ease-out);
  #|}
  #|
  #|label.ev-kpi:hover,
  #|a.ev-kpi:hover {
  #|  border-color: var(--ev-accent);
  #|  background-color: var(--ev-surface-alt);
  #|}
  #|
  #|label.ev-kpi:focus-visible,
  #|a.ev-kpi:focus-visible {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|.ev-kpi-decisions {
  #|  border-inline-start-color: var(--ev-accent);
  #|}
  #|
  #|.ev-kpi-options,
  #|.ev-kpi-tradeoffs,
  #|.ev-kpi-unknowns,
  #|.ev-kpi-evidence,
  #|.ev-kpi-related {
  #|  border-inline-start-color: var(--ev-border-strong);
  #|}
  #|
  #|.ev-kpi-value {
  #|  font-size: 1.45rem;
  #|  font-weight: 700;
  #|  line-height: 1.15;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-kpi-label {
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  color: var(--ev-ink-muted);
  #|  line-height: 1.3;
  #|}
  #|
  #|.ev-kpi-sub {
  #|  font-size: 0.75rem;
  #|  color: var(--ev-ink-muted);
  #|  font-variant-numeric: tabular-nums;
  #|  line-height: 1.35;
  #|}
  #|
  #|.ev-kpi-alert {
  #|  border-inline-start-color: var(--ev-warn-border);
  #|}
  #|
  #|.ev-kpi-alert .ev-kpi-value {
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-dmap-wrap {
  #|  display: grid;
  #|  gap: 0.7rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-dmap-heading {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  letter-spacing: 0.02em;
  #|  text-transform: uppercase;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|ol.ev-dmap {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  display: grid;
  #|  grid-template-columns: repeat(auto-fill, minmax(16rem, 1fr));
  #|  gap: 0.75rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-dmap-item {
  #|  display: flex;
  #|  min-width: 0;
  #|}
  #|
  #|a.ev-dmap-card {
  #|  display: grid;
  #|  gap: 0.45rem;
  #|  align-content: start;
  #|  width: 100%;
  #|  padding: 0.85rem 1rem;
  #|  background-color: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-inline-start: 3px solid var(--ev-border);
  #|  border-radius: 4px;
  #|  color: var(--ev-ink);
  #|  text-decoration: none;
  #|  min-width: 0;
  #|  transition: border-color 160ms var(--ev-ease-out), background-color 160ms var(--ev-ease-out);
  #|}
  #|
  #|a.ev-dmap-card:hover,
  #|a.ev-dmap-card:focus-visible {
  #|  border-color: var(--ev-border-strong);
  #|  border-inline-start-color: var(--ev-accent);
  #|  background-color: var(--ev-surface-alt);
  #|}
  #|
  #|a.ev-dmap-card:focus-visible {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|a.ev-dmap-card:hover .ev-dmap-title,
  #|a.ev-dmap-card:focus-visible .ev-dmap-title {
  #|  color: var(--ev-accent-hover);
  #|  text-decoration: underline;
  #|  text-decoration-thickness: 1px;
  #|  text-underline-offset: 0.18em;
  #|}
  #|
  #|.ev-dmap-no {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  justify-content: center;
  #|  width: fit-content;
  #|  padding: 0.05rem 0.4rem;
  #|  border-radius: 3px;
  #|  background-color: var(--ev-surface-alt);
  #|  border: 1px solid var(--ev-border);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.75rem;
  #|  font-weight: 700;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-dmap-title {
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 600;
  #|  line-height: 1.42;
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|  text-decoration: none;
  #|}
  #|
  #|.ev-dmap-stats {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  align-items: center;
  #|  gap: 0.15rem 0.35rem;
  #|  font-size: 0.75rem;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-dmap-stat + .ev-dmap-stat::before {
  #|  content: "·";
  #|  margin-inline-end: 0.35rem;
  #|  color: var(--ev-border-strong);
  #|}
  #|
  #|.ev-dmap-refs {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.3rem;
  #|  margin-top: 0.1rem;
  #|}
  #|
  #|.ev-dmap-ref {
  #|  display: inline-block;
  #|  padding: 0.04rem 0.38rem;
  #|  border-radius: 3px;
  #|  background-color: var(--ev-accent-soft);
  #|  color: var(--ev-accent);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.75rem;
  #|  font-weight: 600;
  #|}
  #|
  #|.ev-dmap-more {
  #|  display: inline-block;
  #|  padding: 0.04rem 0.3rem;
  #|  font-size: 0.75rem;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-options-summary {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|ol.ev-options {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  display: grid;
  #|  gap: 0;
  #|  border-top: 1px solid var(--ev-border);
  #|  min-width: 0;
  #|}
  #|
  #|li.ev-option {
  #|  display: grid;
  #|  grid-template-columns: minmax(0, 1fr);
  #|  gap: 0.55rem 1.25rem;
  #|  padding: 0.9rem 0.85rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  border-inline-start: 3px solid var(--ev-border);
  #|  background-color: var(--ev-surface);
  #|  min-width: 0;
  #|}
  #|
  #|.ev-option-plain {
  #|  border-inline-start-color: var(--ev-border-strong);
  #|}
  #|
  #|.ev-option-rejected {
  #|  border-inline-start-color: var(--ev-danger-border);
  #|}
  #|
  #|.ev-option-rejected > .ev-option-head .ev-option-title {
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-option-adopted {
  #|  border-inline-start-color: var(--ev-accent);
  #|}
  #|
  #|.ev-option-adopted > .ev-option-head {
  #|  background-color: var(--ev-accent-soft);
  #|  padding: 0.45rem 0.6rem;
  #|  border-radius: 3px;
  #|}
  #|
  #|.ev-option-head {
  #|  display: grid;
  #|  gap: 0.35rem;
  #|  align-content: start;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-option-no {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.75rem;
  #|  font-weight: 700;
  #|  font-variant-numeric: tabular-nums;
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-option-title {
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 700;
  #|  line-height: 1.42;
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-option-body {
  #|  display: grid;
  #|  gap: 0.5rem;
  #|  min-width: 0;
  #|  font-size: var(--ev-text-body);
  #|  line-height: 1.66;
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-options-sub {
  #|  list-style: none;
  #|  margin: 0.45rem 0 0;
  #|  padding: 0 0 0 0.85rem;
  #|  border-inline-start: 1px solid var(--ev-border);
  #|  display: grid;
  #|  gap: 0;
  #|  font-size: var(--ev-text-sm);
  #|}
  #|
  #|.ev-options-sub > li.ev-option {
  #|  padding: 0.65rem;
  #|}
  #|
  #|.ev-verdict {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  gap: 0.28rem;
  #|  width: fit-content;
  #|  padding: 0.08rem 0.48rem;
  #|  border-radius: 3px;
  #|  font-size: 0.75rem;
  #|  font-weight: 700;
  #|  line-height: 1.35;
  #|  border: 1px solid transparent;
  #|}
  #|
  #|.ev-verdict-rejected {
  #|  background-color: var(--ev-danger-bg);
  #|  color: var(--ev-danger-fg);
  #|  border-color: var(--ev-danger-border);
  #|}
  #|
  #|.ev-verdict-adopted {
  #|  background-color: var(--ev-accent-soft);
  #|  color: var(--ev-accent);
  #|  border-color: var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-glyph {
  #|  font-weight: 700;
  #|  line-height: 1;
  #|}
  #|
  #|table.ev-evidence-index,
  #|table.ev-ref-table {
  #|  width: 100%;
  #|  border-collapse: collapse;
  #|  font-size: var(--ev-text-body);
  #|  text-align: left;
  #|}
  #|
  #|table.ev-evidence-index caption,
  #|table.ev-ref-table caption {
  #|  caption-side: top;
  #|  text-align: left;
  #|  padding: 0.68rem 0.9rem;
  #|  font-weight: 700;
  #|  font-size: var(--ev-text-sm);
  #|  border-bottom: 1px solid var(--ev-border);
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-ink);
  #|}
  #|
  #|table.ev-evidence-index th,
  #|table.ev-evidence-index td,
  #|table.ev-ref-table th,
  #|table.ev-ref-table td {
  #|  padding: 0.62rem 0.75rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  vertical-align: top;
  #|  line-height: 1.56;
  #|}
  #|
  #|table.ev-evidence-index th,
  #|table.ev-ref-table th {
  #|  background-color: var(--ev-surface-alt);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|table.ev-evidence-index tbody tr:last-child th,
  #|table.ev-evidence-index tbody tr:last-child td,
  #|table.ev-ref-table tbody tr:last-child th,
  #|table.ev-ref-table tbody tr:last-child td {
  #|  border-bottom: 0;
  #|}
  #|
  #|table.ev-evidence-index a,
  #|table.ev-ref-table a {
  #|  color: var(--ev-accent);
  #|  text-decoration: none;
  #|  text-decoration-thickness: 1px;
  #|  text-underline-offset: 0.18em;
  #|  transition: color 160ms var(--ev-ease-out);
  #|}
  #|
  #|table.ev-evidence-index a:hover,
  #|table.ev-ref-table a:hover {
  #|  color: var(--ev-accent-hover);
  #|  text-decoration: underline;
  #|}
  #|
  #|table.ev-evidence-index a:focus-visible,
  #|table.ev-ref-table a:focus-visible {
  #|  color: var(--ev-accent-hover);
  #|  text-decoration: underline;
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|table.ev-evidence-index th:nth-child(n+2),
  #|table.ev-evidence-index td:nth-child(n+2) {
  #|  text-align: right;
  #|  font-variant-numeric: tabular-nums;
  #|  white-space: nowrap;
  #|}
  #|
  #|.ev-edge {
  #|  display: inline-block;
  #|  padding: 0.06rem 0.42rem;
  #|  border-radius: 3px;
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 0.75rem;
  #|  font-weight: 700;
  #|  white-space: nowrap;
  #|  border: 1px solid transparent;
  #|}
  #|
  #|.ev-edge-depends-on {
  #|  background-color: var(--ev-accent-soft);
  #|  color: var(--ev-accent);
  #|  border-color: var(--ev-accent);
  #|}
  #|
  #|.ev-edge-supersedes {
  #|  background-color: var(--ev-danger-bg);
  #|  color: var(--ev-danger-fg);
  #|  border-color: var(--ev-danger-border);
  #|}
  #|
  #|.ev-edge-ref {
  #|  background-color: var(--ev-surface);
  #|  color: var(--ev-ref-stroke);
  #|  border-color: var(--ev-ref-stroke);
  #|}
  #|
  #|.ev-tldr {
  #|  min-width: 0;
  #|}
  #|
  #|.ev-tldr-grid {
  #|  display: grid;
  #|  grid-template-columns: 1fr;
  #|  border-top: 1px solid var(--ev-border);
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-tldr-grid:has(.ev-revisit-card),
  #|.ev-tldr-grid:has(.ev-verdict-card) {
  #|  grid-template-columns: repeat(auto-fit, minmax(14rem, 1fr));
  #|}
  #|
  #|.ev-card {
  #|  padding: 1rem 1.2rem;
  #|  display: grid;
  #|  grid-template-rows: auto 1fr;
  #|  gap: 0.55rem;
  #|  min-width: 0;
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-tldr-grid:has(.ev-revisit-card) .ev-card,
  #|.ev-tldr-grid:has(.ev-verdict-card) .ev-card {
  #|  grid-template-rows: subgrid;
  #|  grid-row: span 2;
  #|  border-bottom: 0;
  #|  border-inline-end: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-tldr-grid .ev-card:last-child {
  #|  border-bottom: 0;
  #|  border-inline-end: 0;
  #|}
  #|
  #|.ev-card-header {
  #|  display: flex;
  #|  align-items: center;
  #|  justify-content: space-between;
  #|  gap: 0.6rem;
  #|  padding-bottom: 0.4rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-card-title {
  #|  margin: 0;
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 700;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-card-body {
  #|  display: grid;
  #|  gap: 0.45rem;
  #|  align-content: start;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-count-badge {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  justify-content: center;
  #|  min-width: 1.6rem;
  #|  padding: 0.05rem 0.45rem;
  #|  border-radius: 3px;
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  font-variant-numeric: tabular-nums;
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-ink);
  #|  border: 1px solid var(--ev-border-strong);
  #|}
  #|
  #|.ev-unknowns-active {
  #|  background-color: var(--ev-surface);
  #|  border-inline-start: 4px solid var(--ev-warn-border);
  #|}
  #|
  #|.ev-unknowns-active .ev-card-title,
  #|.ev-unknowns-active .ev-count-badge {
  #|  color: var(--ev-warn-fg);
  #|  border-color: var(--ev-warn-border);
  #|}
  #|
  #|.ev-unknowns-active .ev-count-badge {
  #|  background-color: var(--ev-warn-bg);
  #|}
  #|
  #|.ev-unknowns-clear {
  #|  background-color: var(--ev-surface);
  #|  border-inline-start: 4px solid var(--ev-accent);
  #|}
  #|
  #|.ev-unknowns-clear .ev-card-title {
  #|  color: var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-card {
  #|  background-color: var(--ev-surface);
  #|  border-inline-start: 4px solid var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-card .ev-card-title {
  #|  color: var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-line {
  #|  margin: 0;
  #|  font-size: var(--ev-text-body);
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-verdict-weak-note {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-revisit-card {
  #|  background-color: var(--ev-surface);
  #|  border-inline-start: 4px solid var(--ev-forest-deep);
  #|}
  #|
  #|.ev-unknown-cells-note {
  #|  margin: 0.3rem 0 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-empty-notice {
  #|  margin: 0;
  #|  color: var(--ev-ink-muted);
  #|  font-size: var(--ev-text-sm);
  #|}
  #|
  #|.ev-spotlight-diagrams,
  #|.ev-metrics-spotlight,
  #|.ev-compare-stack {
  #|  display: grid;
  #|  gap: 1.25rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-lens-section {
  #|  display: grid;
  #|  gap: 0.75rem;
  #|  padding-top: 1.15rem;
  #|  border-top: 1px solid var(--ev-border);
  #|  min-width: 0;
  #|}
  #|
  #|.ev-status-strip {
  #|  padding: 0.75rem 1.05rem;
  #|  background-color: var(--ev-surface);
  #|  border-top: 0;
  #|  border-inline-start: 3px solid var(--ev-accent);
  #|  gap: 0.35rem;
  #|}
  #|
  #|.ev-lens-section-heading,
  #|.ev-archive-heading {
  #|  margin: 0;
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 700;
  #|  line-height: 1.4;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-lens-section-body,
  #|.ev-section-body {
  #|  display: grid;
  #|  gap: 0.75rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-heading {
  #|  margin: 0.65rem 0 0.15rem;
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 700;
  #|  line-height: 1.4;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-h2 {
  #|  font-size: var(--ev-text-heading);
  #|}
  #|
  #|.ev-paragraph {
  #|  margin: 0;
  #|  max-width: 65ch;
  #|  font-size: var(--ev-text-body);
  #|  line-height: 1.68;
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-list {
  #|  margin: 0;
  #|  padding-inline-start: 1.35rem;
  #|  display: grid;
  #|  gap: 0.45rem;
  #|  max-width: 65ch;
  #|  font-size: var(--ev-text-body);
  #|  line-height: 1.65;
  #|}
  #|
  #|.ev-list:has(> li > .ev-lead-list),
  #|.ev-list:has(> li > .ev-table-scroll),
  #|.ev-list:has(> li > .ev-flow-figure),
  #|.ev-list:has(> li > .ev-metrics-figure),
  #|.ev-list:has(> li > .ev-tree-figure) {
  #|  max-width: none;
  #|}
  #|
  #|.ev-list li {
  #|  min-width: 0;
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-list li > .ev-list {
  #|  margin-block-start: 0.35rem;
  #|}
  #|
  #|.ev-list li > .ev-paragraph,
  #|.ev-list li > .ev-code-block,
  #|.ev-list li > .ev-table-scroll,
  #|.ev-list li > .ev-tree-figure,
  #|.ev-list li > .ev-flow-figure,
  #|.ev-list li > .ev-metrics-figure,
  #|.ev-list li > .ev-compare-figure,
  #|.ev-list li > .ev-compare-ref {
  #|  margin-block-start: 0.5rem;
  #|}
  #|
  #|.ev-lead-list {
  #|  list-style: none;
  #|  padding-inline-start: 0;
  #|  max-width: none;
  #|  gap: 0;
  #|  border-top: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-lead-row {
  #|  display: grid;
  #|  grid-template-columns: minmax(11rem, 15rem) minmax(0, 1fr);
  #|  gap: 0.35rem 1.5rem;
  #|  padding: 0.72rem 0;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  align-items: start;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-lead-key {
  #|  min-width: 0;
  #|  font-size: var(--ev-text-body);
  #|  line-height: 1.5;
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-lead-val {
  #|  min-width: 0;
  #|  font-size: var(--ev-text-body);
  #|  line-height: 1.66;
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-lead-row-plain .ev-lead-val {
  #|  grid-column: 1 / -1;
  #|}
  #|
  #|.ev-lead-val > .ev-list,
  #|.ev-lead-val > .ev-table-scroll,
  #|.ev-lead-val > .ev-code-block,
  #|.ev-lead-val > .ev-paragraph,
  #|.ev-lead-val > .ev-flow-figure,
  #|.ev-lead-val > .ev-metrics-figure,
  #|.ev-lead-val > .ev-tree-figure {
  #|  margin-block-start: 0.45rem;
  #|  max-width: none;
  #|}
  #|
  #|.ev-inline-code {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  padding: 0.1em 0.32em;
  #|  border-radius: 3px;
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-forest-deep);
  #|  border: 0;
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-adr-ref {
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  color: var(--ev-accent);
  #|}
  #|
  #|.ev-link {
  #|  color: var(--ev-accent);
  #|  text-decoration: underline;
  #|  text-decoration-thickness: 1px;
  #|  text-underline-offset: 0.18em;
  #|  transition: color 160ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-link:hover {
  #|  color: var(--ev-accent-hover);
  #|}
  #|
  #|.ev-blocked-link {
  #|  color: var(--ev-ink-muted);
  #|  text-decoration: line-through dotted;
  #|}
  #|
  #|.ev-code-block {
  #|  margin: 0;
  #|  padding: 0.95rem 1.15rem;
  #|  overflow-x: auto;
  #|  border-radius: 4px;
  #|  background-color: var(--ev-code-bg);
  #|  color: var(--ev-code-fg);
  #|  border: 1px solid var(--ev-code-border);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: var(--ev-text-sm);
  #|  line-height: 1.56;
  #|  max-width: 100%;
  #|}
  #|
  #|.ev-code-block code {
  #|  font-family: inherit;
  #|  font-size: inherit;
  #|  white-space: pre;
  #|}
  #|
  #|.ev-table-scroll {
  #|  min-width: 0;
  #|  max-width: 100%;
  #|  overflow-x: auto;
  #|  background-color: var(--ev-surface);
  #|  border-top: 2px solid var(--ev-rule-strong);
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-md-table,
  #|.ev-compare-table {
  #|  width: 100%;
  #|  border-collapse: collapse;
  #|  font-size: var(--ev-text-body);
  #|  text-align: left;
  #|}
  #|
  #|.ev-md-table th,
  #|.ev-md-table td,
  #|.ev-compare-table th,
  #|.ev-compare-table td {
  #|  padding: 0.72rem 0.75rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  vertical-align: top;
  #|  line-height: 1.6;
  #|}
  #|
  #|.ev-md-table tbody tr:last-child td,
  #|.ev-compare-table tbody tr:last-child th,
  #|.ev-compare-table tbody tr:last-child td {
  #|  border-bottom: 0;
  #|}
  #|
  #|.ev-md-table th {
  #|  background-color: var(--ev-surface-alt);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-compare-figure {
  #|  container-type: inline-size;
  #|  margin: 0;
  #|  display: grid;
  #|  gap: 0;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-compare-caption {
  #|  caption-side: top;
  #|  text-align: left;
  #|  padding: 0.68rem 0.9rem;
  #|  font-weight: 700;
  #|  font-size: var(--ev-text-sm);
  #|  border-bottom: 1px solid var(--ev-border);
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-col-criterion {
  #|  font-weight: 700;
  #|  background-color: var(--ev-surface-alt);
  #|  font-size: var(--ev-text-sm);
  #|  min-width: 9.5rem;
  #|}
  #|
  #|.ev-row-criterion {
  #|  font-weight: 700;
  #|  background-color: var(--ev-surface);
  #|  min-width: 9.5rem;
  #|}
  #|
  #|.ev-col-option {
  #|  font-weight: 700;
  #|  background-color: var(--ev-surface-alt);
  #|  font-size: var(--ev-text-sm);
  #|}
  #|
  #|.ev-option-label {
  #|  display: block;
  #|}
  #|
  #|.ev-col-verdict {
  #|  background-color: var(--ev-accent-soft);
  #|}
  #|
  #|th.ev-col-verdict {
  #|  border-top: 3px solid var(--ev-accent);
  #|}
  #|
  #|.ev-verdict-badge {
  #|  display: inline-block;
  #|  margin-top: 0.25rem;
  #|  padding: 0.08rem 0.42rem;
  #|  border-radius: 3px;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  background-color: var(--ev-accent);
  #|  color: var(--ev-accent-on-solid);
  #|}
  #|
  #|.ev-rating-cell {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  gap: 0.48rem;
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
  #|  stroke: var(--ev-warn-accent);
  #|  stroke-width: 1.5;
  #|  stroke-dasharray: 2 2;
  #|}
  #|
  #|.ev-rating-label {
  #|  font-weight: 600;
  #|  font-size: var(--ev-text-sm);
  #|  font-variant-numeric: tabular-nums;
  #|}
  #|
  #|.ev-cell-weak {
  #|  background-color: var(--ev-warn-bg);
  #|  box-shadow: inset 3px 0 0 var(--ev-warn-border);
  #|}
  #|
  #|.ev-weak-badge {
  #|  display: inline-block;
  #|  padding: 0.04rem 0.35rem;
  #|  border-radius: 3px;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  color: var(--ev-warn-fg);
  #|  border: 1px solid var(--ev-warn-border);
  #|  background-color: var(--ev-surface);
  #|}
  #|
  #|.ev-audit-notice {
  #|  margin: 0;
  #|  padding: 0.65rem 0.95rem;
  #|  background-color: var(--ev-warn-bg);
  #|  color: var(--ev-warn-fg);
  #|  border: 1px solid var(--ev-warn-border);
  #|  border-top: 0;
  #|  border-inline-start-width: 4px;
  #|  font-size: var(--ev-text-sm);
  #|  line-height: 1.55;
  #|}
  #|
  #|.ev-verdict-audit {
  #|  border-top: 1px solid var(--ev-warn-border);
  #|  padding: 0.45rem 0.7rem;
  #|}
  #|
  #|.ev-compare-ref {
  #|  margin: 0;
  #|  padding: 0.5rem 0.8rem;
  #|  border-inline-start: 3px solid var(--ev-accent);
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-ink-muted);
  #|  font-size: var(--ev-text-sm);
  #|}
  #|
  #|.ev-panel-toolbar {
  #|  display: flex;
  #|  align-items: center;
  #|  justify-content: space-between;
  #|  gap: 0.85rem;
  #|  flex-wrap: wrap;
  #|  padding-bottom: 0.85rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-spotlight-toggle {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  gap: 0.6rem;
  #|  padding: 0.42rem 0.85rem;
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 4px;
  #|  background-color: var(--ev-surface-alt);
  #|  color: var(--ev-ink);
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  cursor: pointer;
  #|  user-select: none;
  #|  transition: background-color 160ms var(--ev-ease-out), border-color 160ms var(--ev-ease-out), color 160ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-spotlight-toggle:hover {
  #|  border-color: var(--ev-accent);
  #|}
  #|
  #|.ev-switch-track {
  #|  position: relative;
  #|  width: 2rem;
  #|  height: 1.125rem;
  #|  background-color: var(--ev-switch-off);
  #|  border-radius: 999px;
  #|  flex: 0 0 auto;
  #|  transition: background-color 180ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-switch-thumb {
  #|  position: absolute;
  #|  top: 2px;
  #|  left: 2px;
  #|  width: 0.875rem;
  #|  height: 0.875rem;
  #|  border-radius: 50%;
  #|  background-color: var(--ev-surface);
  #|  transition: transform 180ms var(--ev-ease-out);
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-panel-toolbar .ev-spotlight-toggle {
  #|  background-color: var(--ev-warn-bg);
  #|  border-color: var(--ev-warn-border);
  #|  color: var(--ev-ink);
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-panel-toolbar .ev-switch-track {
  #|  background-color: var(--ev-warn-accent);
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-panel-toolbar .ev-switch-thumb {
  #|  transform: translateX(0.875rem);
  #|}
  #|
  #|#ev-spotlight-unknowns:focus-visible ~ .ev-panel-toolbar .ev-spotlight-toggle {
  #|  outline: 2px solid var(--ev-accent);
  #|  outline-offset: 2px;
  #|}
  #|
  #|.ev-quad-grid {
  #|  display: grid;
  #|  grid-template-columns: repeat(2, minmax(0, 1fr));
  #|  border-bottom: 1px solid var(--ev-border);
  #|  min-width: 0;
  #|}
  #|
  #|.ev-quad {
  #|  padding: 1.2rem 1.35rem 1.35rem 1.15rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  display: grid;
  #|  gap: 0.6rem;
  #|  align-content: start;
  #|  min-width: 0;
  #|  transition: opacity 200ms var(--ev-ease-out), background-color 200ms var(--ev-ease-out), border-color 200ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-quad:nth-child(odd) {
  #|  border-inline-end: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-quad:nth-last-child(-n+2) {
  #|  border-bottom: 0;
  #|}
  #|
  #|.ev-quad-gains {
  #|  border-inline-start: 4px solid var(--ev-accent);
  #|}
  #|
  #|.ev-quad-losses {
  #|  border-inline-start: 4px solid var(--ev-danger-border);
  #|}
  #|
  #|.ev-quad-risks {
  #|  border-inline-start: 4px solid var(--ev-warn-border);
  #|}
  #|
  #|.ev-quad-unknowns {
  #|  border-inline-start: 4px solid var(--ev-forest-deep);
  #|}
  #|
  #|.ev-quad-title {
  #|  margin: 0;
  #|  font-size: var(--ev-text-body);
  #|  font-weight: 700;
  #|  line-height: 1.35;
  #|}
  #|
  #|.ev-quad-gains .ev-quad-title {
  #|  color: var(--ev-accent);
  #|}
  #|
  #|.ev-quad-losses .ev-quad-title {
  #|  color: var(--ev-danger-fg);
  #|}
  #|
  #|.ev-quad-risks .ev-quad-title {
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-quad-unknowns .ev-quad-title {
  #|  color: var(--ev-forest-deep);
  #|}
  #|
  #|.ev-quad-body {
  #|  display: grid;
  #|  gap: 0.55rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-quad-gates {
  #|  margin-top: 0.55rem;
  #|  padding-top: 0.7rem;
  #|  border-top: 1px solid var(--ev-border);
  #|  display: grid;
  #|  gap: 0.45rem;
  #|}
  #|
  #|.ev-quad-subtitle {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-dim {
  #|  opacity: 0.3;
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-risks {
  #|  opacity: 0.52;
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-unknowns {
  #|  opacity: 1;
  #|  background-color: var(--ev-warn-bg);
  #|  border-inline-start-color: var(--ev-warn-border);
  #|}
  #|
  #|#ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-unknowns .ev-quad-title {
  #|  color: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-tree-figure,
  #|.ev-flow-figure,
  #|.ev-metrics-figure,
  #|.ev-dep-figure {
  #|  margin: 0;
  #|  padding: 1rem 1rem 0.8rem;
  #|  background-color: var(--ev-surface-alt);
  #|  border-top: 1px solid var(--ev-border);
  #|  border-bottom: 1px solid var(--ev-border);
  #|  display: grid;
  #|  gap: 0.7rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-metrics-figure {
  #|  border-top: 2px solid var(--ev-rule-strong);
  #|  border-bottom: 0;
  #|}
  #|
  #|.ev-tree-caption,
  #|.ev-flow-caption,
  #|.ev-metrics-caption,
  #|.ev-dep-caption {
  #|  font-weight: 700;
  #|  font-size: var(--ev-text-body);
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-metrics-unit {
  #|  font-weight: 500;
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-svg-scroll {
  #|  min-width: 0;
  #|  max-width: 100%;
  #|  overflow-x: auto;
  #|  background-color: transparent;
  #|  border: 0;
  #|  padding: 0;
  #|}
  #|
  #|.ev-tree-svg,
  #|.ev-flow-svg,
  #|.ev-metrics-svg,
  #|.ev-dep-svg {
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
  #|  fill: var(--ev-surface);
  #|  stroke: var(--ev-border-strong);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-tree-node-root .ev-tree-box {
  #|  fill: var(--ev-accent-soft);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-tree-box-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 13px;
  #|  font-weight: 600;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-tree-box-note {
  #|  fill: var(--ev-ink-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-flat-list {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  border-top: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-flat-item {
  #|  padding: 0.55rem 0.25rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.25rem 0.75rem;
  #|  align-items: baseline;
  #|}
  #|
  #|.ev-tree-label {
  #|  font-weight: 600;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-tree-note {
  #|  color: var(--ev-ink-muted);
  #|  font-size: var(--ev-text-sm);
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
  #|  padding-inline-start: 0.35rem;
  #|}
  #|
  #|.ev-tree-ortho-item {
  #|  position: relative;
  #|  padding-top: 0.42rem;
  #|  padding-inline-start: 1rem;
  #|}
  #|
  #|.ev-tree-ortho-item::before {
  #|  content: "";
  #|  position: absolute;
  #|  top: 0;
  #|  inset-inline-start: 0;
  #|  width: 0.8rem;
  #|  height: 1.1rem;
  #|  border-inline-start: 1.5px solid var(--ev-tree-line);
  #|  border-bottom: 1.5px solid var(--ev-tree-line);
  #|}
  #|
  #|.ev-tree-ortho-item::after {
  #|  content: "";
  #|  position: absolute;
  #|  top: 1.1rem;
  #|  bottom: 0;
  #|  inset-inline-start: 0;
  #|  border-inline-start: 1.5px solid var(--ev-tree-line);
  #|}
  #|
  #|.ev-tree-ortho-item:last-child::after {
  #|  display: none;
  #|}
  #|
  #|.ev-tree-ortho-node {
  #|  display: inline-flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.25rem 0.6rem;
  #|  align-items: baseline;
  #|  padding: 0.35rem 0.65rem;
  #|  background-color: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-radius: 3px;
  #|  max-width: 100%;
  #|}
  #|
  #|.ev-flow-lane-bg {
  #|  fill: var(--ev-surface);
  #|  stroke: var(--ev-border);
  #|  stroke-width: 1;
  #|}
  #|
  #|.ev-flow-lane-bg-alt {
  #|  fill: var(--ev-surface-alt);
  #|}
  #|
  #|.ev-flow-lane-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 12px;
  #|  font-weight: 700;
  #|  text-anchor: start;
  #|}
  #|
  #|.ev-flow-zone {
  #|  stroke-width: 1;
  #|}
  #|
  #|.ev-flow-zone-reversible {
  #|  fill: var(--ev-zone-rev-fill);
  #|  stroke: var(--ev-zone-rev-stroke);
  #|}
  #|
  #|.ev-flow-zone-gate {
  #|  fill: var(--ev-zone-gate-fill);
  #|  stroke: var(--ev-warn-border);
  #|  stroke-dasharray: 4 3;
  #|}
  #|
  #|.ev-flow-zone-irreversible {
  #|  fill: var(--ev-zone-irrev-fill);
  #|  stroke: var(--ev-zone-irrev-stroke);
  #|}
  #|
  #|.ev-flow-zone-label {
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  font-weight: 700;
  #|  text-anchor: start;
  #|  fill: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-flow-zone-label-reversible {
  #|  fill: var(--ev-accent);
  #|}
  #|
  #|.ev-flow-zone-label-gate {
  #|  fill: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-flow-zone-label-irreversible {
  #|  fill: var(--ev-danger-fg);
  #|}
  #|
  #|.ev-flow-edge {
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 1.75;
  #|  fill: none;
  #|}
  #|
  #|.ev-flow-arrow {
  #|  fill: var(--ev-accent);
  #|}
  #|
  #|.ev-flow-edge-label {
  #|  fill: var(--ev-ink-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  font-weight: 600;
  #|  text-anchor: middle;
  #|  paint-order: stroke;
  #|  stroke: var(--ev-surface-alt);
  #|  stroke-width: 4px;
  #|  stroke-linejoin: round;
  #|}
  #|
  #|.ev-flow-box {
  #|  fill: var(--ev-surface);
  #|  stroke: var(--ev-border-strong);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-flow-box-reversible {
  #|  stroke: var(--ev-accent);
  #|}
  #|
  #|.ev-flow-box-zone-gate,
  #|.ev-flow-box-gate {
  #|  fill: var(--ev-warn-bg);
  #|  stroke: var(--ev-warn-border);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-flow-box-irreversible {
  #|  fill: var(--ev-danger-bg);
  #|  stroke: var(--ev-danger-border);
  #|  stroke-width: 1.75;
  #|}
  #|
  #|.ev-flow-box-start {
  #|  fill: var(--ev-accent-soft);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-flow-box-end {
  #|  fill: var(--ev-forest-deep);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-flow-box-end.ev-flow-box-irreversible {
  #|  stroke: var(--ev-danger-border);
  #|}
  #|
  #|.ev-flow-gate-cap {
  #|  fill: var(--ev-warn-accent);
  #|}
  #|
  #|.ev-flow-box-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 13px;
  #|  font-weight: 700;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-flow-box-note {
  #|  fill: var(--ev-ink-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-flow-node-gate .ev-flow-box-label {
  #|  fill: var(--ev-warn-fg);
  #|}
  #|
  #|.ev-flow-node-irreversible .ev-flow-box-label {
  #|  fill: var(--ev-danger-fg);
  #|}
  #|
  #|.ev-flow-node-end .ev-flow-box-label {
  #|  fill: var(--ev-ink-on-dark);
  #|}
  #|
  #|.ev-flow-node-end .ev-flow-box-note {
  #|  fill: var(--ev-ink-on-dark-muted);
  #|}
  #|
  #|.ev-flow-fallback {
  #|  margin: 0;
  #|  padding-inline-start: 1.4rem;
  #|  display: grid;
  #|  gap: 0.55rem;
  #|}
  #|
  #|.ev-flow-fallback-item {
  #|  padding: 0.6rem 0.85rem;
  #|  background-color: var(--ev-surface);
  #|  border: 1px solid var(--ev-border);
  #|  border-inline-start: 4px solid var(--ev-border-strong);
  #|  display: grid;
  #|  gap: 0.25rem;
  #|}
  #|
  #|.ev-flow-fallback-item.ev-flow-zone-reversible {
  #|  border-inline-start-color: var(--ev-accent);
  #|}
  #|
  #|.ev-flow-fallback-item.ev-flow-zone-gate {
  #|  border-inline-start-color: var(--ev-warn-border);
  #|  background-color: var(--ev-warn-bg);
  #|}
  #|
  #|.ev-flow-fallback-item.ev-flow-zone-irreversible {
  #|  border-inline-start-color: var(--ev-danger-border);
  #|  background-color: var(--ev-danger-bg);
  #|}
  #|
  #|.ev-flow-fallback-head {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  align-items: baseline;
  #|  justify-content: space-between;
  #|  gap: 0.25rem 0.75rem;
  #|}
  #|
  #|.ev-flow-fallback-meta,
  #|.ev-flow-fallback-note,
  #|.ev-flow-fallback-edges {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-metric-track {
  #|  fill: var(--ev-track-bg);
  #|}
  #|
  #|.ev-metric-seg-ok {
  #|  fill: var(--ev-bar-ok);
  #|  background-color: var(--ev-bar-ok);
  #|}
  #|
  #|.ev-metric-seg-accent {
  #|  fill: var(--ev-bar-accent);
  #|  background-color: var(--ev-bar-accent);
  #|}
  #|
  #|.ev-metric-seg-warn {
  #|  fill: var(--ev-bar-warn);
  #|  background-color: var(--ev-bar-warn);
  #|}
  #|
  #|.ev-metric-seg-danger {
  #|  fill: var(--ev-bar-danger);
  #|  background-color: var(--ev-bar-danger);
  #|}
  #|
  #|.ev-metric-seg-neutral {
  #|  fill: var(--ev-bar-neutral);
  #|  background-color: var(--ev-bar-neutral);
  #|}
  #|
  #|.ev-metric-seg-pct {
  #|  fill: #ffffff;
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  font-weight: 700;
  #|  text-anchor: middle;
  #|  font-variant-numeric: tabular-nums;
  #|}
  #|
  #|.ev-metric-legend {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  border-top: 1px solid var(--ev-border);
  #|  font-size: var(--ev-text-sm);
  #|  font-variant-numeric: tabular-nums;
  #|}
  #|
  #|.ev-metric-legend-item {
  #|  display: grid;
  #|  grid-template-columns: auto minmax(0, 1fr) auto auto;
  #|  align-items: center;
  #|  gap: 0.6rem;
  #|  padding: 0.38rem 0.2rem;
  #|  border-bottom: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-metric-swatch {
  #|  width: 0.75rem;
  #|  height: 0.75rem;
  #|  border-radius: 2px;
  #|  display: inline-block;
  #|}
  #|
  #|.ev-metric-legend-label {
  #|  color: var(--ev-ink);
  #|  overflow-wrap: anywhere;
  #|}
  #|
  #|.ev-metric-legend-val {
  #|  font-family: var(--ev-font-mono);
  #|  font-weight: 600;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-metric-legend-pct {
  #|  font-family: var(--ev-font-mono);
  #|  color: var(--ev-ink-muted);
  #|  min-width: 3.6rem;
  #|  text-align: right;
  #|}
  #|
  #|.ev-metric-axis {
  #|  stroke: var(--ev-border-strong);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-metric-grid {
  #|  stroke: var(--ev-border);
  #|  stroke-width: 1;
  #|}
  #|
  #|.ev-metric-row-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 12px;
  #|  font-weight: 600;
  #|  text-anchor: end;
  #|}
  #|
  #|.ev-metric-val-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 12px;
  #|  font-weight: 600;
  #|  text-anchor: start;
  #|  font-variant-numeric: tabular-nums;
  #|}
  #|
  #|.ev-metric-row-note {
  #|  fill: var(--ev-ink-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  text-anchor: start;
  #|}
  #|
  #|.ev-metric-threshold {
  #|  stroke: var(--ev-danger-border);
  #|  stroke-width: 1.75;
  #|  stroke-dasharray: 4 3;
  #|}
  #|
  #|.ev-metric-break {
  #|  stroke: var(--ev-danger-border);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-metric-threshold-label {
  #|  fill: var(--ev-danger-fg);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  font-weight: 700;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-metric-threshold-label-start {
  #|  text-anchor: start;
  #|}
  #|
  #|.ev-metric-threshold-label-end {
  #|  text-anchor: end;
  #|}
  #|
  #|.ev-dep-edge {
  #|  fill: none;
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-dep-edge.ev-dep-supersedes {
  #|  stroke: var(--ev-danger-border);
  #|  stroke-dasharray: 5 3;
  #|}
  #|
  #|.ev-dep-edge.ev-dep-depends {
  #|  stroke: var(--ev-accent);
  #|}
  #|
  #|.ev-dep-edge.ev-dep-ref {
  #|  stroke: var(--ev-ref-stroke);
  #|}
  #|
  #|.ev-dep-arrow.ev-dep-supersedes {
  #|  fill: var(--ev-danger-border);
  #|}
  #|
  #|.ev-dep-arrow.ev-dep-depends {
  #|  fill: var(--ev-accent);
  #|}
  #|
  #|.ev-dep-arrow.ev-dep-ref {
  #|  fill: var(--ev-ref-stroke);
  #|}
  #|
  #|.ev-dep-box {
  #|  fill: var(--ev-surface);
  #|  stroke-width: 1.5;
  #|}
  #|
  #|.ev-dep-box.ev-dep-supersedes {
  #|  fill: var(--ev-danger-bg);
  #|  stroke: var(--ev-danger-border);
  #|}
  #|
  #|.ev-dep-box.ev-dep-depends {
  #|  fill: var(--ev-surface);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 1.8;
  #|}
  #|
  #|.ev-dep-box.ev-dep-ref {
  #|  fill: var(--ev-surface);
  #|  stroke: var(--ev-ref-stroke);
  #|  stroke-width: 1.4;
  #|}
  #|
  #|.ev-dep-box-current {
  #|  fill: var(--ev-forest-deep);
  #|  stroke: var(--ev-accent);
  #|  stroke-width: 2;
  #|}
  #|
  #|.ev-dep-label {
  #|  fill: var(--ev-ink);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 12px;
  #|  font-weight: 700;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-dep-role {
  #|  fill: var(--ev-ink-muted);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 11px;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-dep-node.ev-dep-supersedes .ev-dep-role {
  #|  fill: var(--ev-danger-fg);
  #|}
  #|
  #|.ev-dep-node.ev-dep-depends .ev-dep-role {
  #|  fill: var(--ev-accent);
  #|}
  #|
  #|.ev-dep-current-label {
  #|  fill: var(--ev-ink-on-dark);
  #|  font-family: var(--ev-font-sans);
  #|  font-size: 13px;
  #|  font-weight: 700;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-dep-current-status {
  #|  fill: var(--ev-accent-bright);
  #|  font-family: var(--ev-font-mono);
  #|  font-size: 11px;
  #|  font-weight: 600;
  #|  text-anchor: middle;
  #|}
  #|
  #|.ev-dep-legend {
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.45rem 1.2rem;
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-dep-legend-item {
  #|  display: inline-flex;
  #|  align-items: center;
  #|  gap: 0.4rem;
  #|}
  #|
  #|.ev-dep-swatch {
  #|  width: 0.75rem;
  #|  height: 0.75rem;
  #|  border-radius: 2px;
  #|  display: inline-block;
  #|}
  #|
  #|.ev-dep-swatch.ev-dep-supersedes {
  #|  background-color: var(--ev-danger-border);
  #|}
  #|
  #|.ev-dep-swatch.ev-dep-depends {
  #|  background-color: var(--ev-accent);
  #|}
  #|
  #|.ev-dep-swatch.ev-dep-ref {
  #|  background-color: var(--ev-ref-stroke);
  #|}
  #|
  #|.ev-dep-fallback {
  #|  display: grid;
  #|  grid-template-columns: repeat(auto-fit, minmax(14rem, 1fr));
  #|  gap: 1rem;
  #|}
  #|
  #|.ev-dep-fallback-group {
  #|  padding-inline-start: 0.85rem;
  #|  border-inline-start: 3px solid var(--ev-border-strong);
  #|  display: grid;
  #|  gap: 0.4rem;
  #|  align-content: start;
  #|}
  #|
  #|.ev-dep-fallback-group.ev-dep-supersedes {
  #|  border-inline-start-color: var(--ev-danger-border);
  #|}
  #|
  #|.ev-dep-fallback-group.ev-dep-depends {
  #|  border-inline-start-color: var(--ev-accent);
  #|}
  #|
  #|.ev-dep-fallback-heading {
  #|  margin: 0;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 700;
  #|  color: var(--ev-ink);
  #|}
  #|
  #|.ev-dep-fallback-list {
  #|  list-style: none;
  #|  margin: 0;
  #|  padding: 0;
  #|  display: flex;
  #|  flex-wrap: wrap;
  #|  gap: 0.35rem 0.7rem;
  #|}
  #|
  #|.ev-sections {
  #|  display: grid;
  #|  gap: 0;
  #|  border-top: 2px solid var(--ev-rule-strong);
  #|  padding-top: 0.9rem;
  #|  min-width: 0;
  #|}
  #|
  #|.ev-sections .ev-archive-heading {
  #|  margin-bottom: 0.45rem;
  #|}
  #|
  #|.ev-section,
  #|.ev-conseq-full {
  #|  border-bottom: 1px solid var(--ev-border);
  #|  min-width: 0;
  #|}
  #|
  #|.ev-conseq-full {
  #|  border-top: 1px solid var(--ev-border);
  #|}
  #|
  #|.ev-section-summary,
  #|.ev-conseq-summary {
  #|  cursor: pointer;
  #|  padding: 0.82rem 0.25rem;
  #|  font-weight: 700;
  #|  font-size: var(--ev-text-body);
  #|  color: var(--ev-ink);
  #|  list-style: none;
  #|  display: flex;
  #|  align-items: center;
  #|  justify-content: flex-start;
  #|  gap: 0.55rem;
  #|  transition: color 160ms var(--ev-ease-out);
  #|}
  #|
  #|.ev-section-summary::-webkit-details-marker,
  #|.ev-conseq-summary::-webkit-details-marker {
  #|  display: none;
  #|}
  #|
  #|.ev-section-summary::after,
  #|.ev-conseq-summary::after {
  #|  content: "Show";
  #|  margin-inline-start: auto;
  #|  font-size: var(--ev-text-sm);
  #|  font-weight: 600;
  #|  color: var(--ev-accent);
  #|  flex: 0 0 auto;
  #|}
  #|
  #|.ev-section[open] > .ev-section-summary::after,
  #|.ev-conseq-full[open] > .ev-conseq-summary::after {
  #|  content: "Hide";
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-section-summary:hover,
  #|.ev-conseq-summary:hover {
  #|  color: var(--ev-accent);
  #|}
  #|
  #|.ev-section-count {
  #|  font-weight: 500;
  #|  font-size: var(--ev-text-sm);
  #|  color: var(--ev-ink-muted);
  #|}
  #|
  #|.ev-section-body {
  #|  padding: 0.25rem 0 1.25rem;
  #|}
  #|
  #|@supports selector(::details-content) {
  #|  .ev-section[open]::details-content,
  #|  .ev-conseq-full[open]::details-content {
  #|    border-top: 1px solid var(--ev-border);
  #|  }
  #|}
  #|
  #|@container ev-panel (min-width: 48rem) {
  #|  li.ev-option {
  #|    grid-template-columns: 16rem minmax(0, 1fr);
  #|    align-items: start;
  #|  }
  #|}
  #|
  #|@container ev-panel (min-width: 60rem) {
  #|  .ev-lens-layout:has(> .ev-rail) {
  #|    grid-template-columns: minmax(0, 1fr) 15rem;
  #|    gap: 2.5rem;
  #|    align-items: start;
  #|  }
  #|  .ev-rail {
  #|    display: block;
  #|  }
  #|}
  #|
  #|.ev-console-expanded .ev-rail {
  #|  display: none;
  #|}
  #|
  #|.ev-console-expanded .ev-lens-layout,
  #|.ev-console-expanded .ev-lens-layout:has(> .ev-rail) {
  #|  grid-template-columns: minmax(0, 1fr);
  #|}
  #|
  #|@container ev-stage (max-width: 48rem) {
  #|  .ev-tldr-grid:has(.ev-revisit-card),
  #|  .ev-tldr-grid:has(.ev-verdict-card) {
  #|    grid-template-columns: 1fr;
  #|  }
  #|  .ev-tldr-grid:has(.ev-revisit-card) .ev-card,
  #|  .ev-tldr-grid:has(.ev-verdict-card) .ev-card {
  #|    grid-template-rows: auto 1fr;
  #|    grid-row: auto;
  #|    border-inline-end: 0;
  #|    border-bottom: 1px solid var(--ev-border);
  #|  }
  #|  .ev-tldr-grid .ev-card:last-child {
  #|    border-bottom: 0;
  #|  }
  #|}
  #|
  #|@container (max-width: 36rem) {
  #|  .ev-compare-table th,
  #|  .ev-compare-table td {
  #|    padding: 0.48rem 0.58rem;
  #|    font-size: var(--ev-text-sm);
  #|  }
  #|}
  #|
  #|@media (max-width: 920px) {
  #|  .ev-quad-grid {
  #|    grid-template-columns: 1fr;
  #|  }
  #|  .ev-quad:nth-child(odd) {
  #|    border-inline-end: 0;
  #|  }
  #|  .ev-quad:nth-last-child(-n+2) {
  #|    border-bottom: 1px solid var(--ev-border);
  #|  }
  #|  .ev-quad:last-child {
  #|    border-bottom: 0;
  #|  }
  #|}
  #|
  #|@media (max-width: 680px) {
  #|  .ev-header-inner {
  #|    padding: 1.15rem 1rem 0.9rem;
  #|  }
  #|  .ev-lens-bar {
  #|    padding-inline: 1rem;
  #|    grid-auto-flow: row;
  #|    grid-template-columns: repeat(2, minmax(0, 1fr));
  #|  }
  #|  .ev-lens-tab {
  #|    padding: 0.62rem 0.5rem;
  #|  }
  #|  .ev-lens-tab:last-child:nth-child(odd) {
  #|    grid-column: span 2;
  #|  }
  #|  .ev-main {
  #|    padding: 0 1rem 1.75rem;
  #|  }
  #|  .ev-panel {
  #|    padding: 1.2rem 1rem 1.5rem;
  #|  }
  #|  .ev-lead-row {
  #|    grid-template-columns: 1fr;
  #|    gap: 0.25rem;
  #|  }
  #|  .ev-quad {
  #|    padding: 1rem 0.85rem;
  #|  }
  #|  .ev-tree-figure,
  #|  .ev-flow-figure,
  #|  .ev-metrics-figure,
  #|  .ev-dep-figure {
  #|    padding: 0.75rem;
  #|  }
  #|}
  #|
  #|@media (prefers-reduced-motion: reduce) {
  #|  .ev-lens-tab,
  #|  .ev-link,
  #|  .ev-rail-list a,
  #|  table.ev-evidence-index a,
  #|  table.ev-ref-table a,
  #|  .ev-kpi,
  #|  a.ev-dmap-card,
  #|  .ev-meta-more > summary,
  #|  .ev-spotlight-toggle,
  #|  .ev-switch-track,
  #|  .ev-switch-thumb,
  #|  .ev-quad,
  #|  .ev-section-summary,
  #|  .ev-conseq-summary {
  #|    transition: none;
  #|  }
  #|  #ev-lens-1:checked ~ .ev-lens-panels .ev-panel-1,
  #|  #ev-lens-2:checked ~ .ev-lens-panels .ev-panel-2,
  #|  #ev-lens-3:checked ~ .ev-lens-panels .ev-panel-3,
  #|  #ev-lens-4:checked ~ .ev-lens-panels .ev-panel-4,
  #|  #ev-lens-5:checked ~ .ev-lens-panels .ev-panel-5 {
  #|    animation: none;
  #|  }
  #|}
  #|
  #|@media (forced-colors: active) {
  #|  .ev-header,
  #|  .ev-workpane,
  #|  .ev-card,
  #|  .ev-quad,
  #|  .ev-table-scroll,
  #|  .ev-svg-scroll,
  #|  .ev-section,
  #|  .ev-conseq-full,
  #|  .ev-tree-figure,
  #|  .ev-flow-figure,
  #|  .ev-metrics-figure,
  #|  .ev-dep-figure,
  #|  .ev-tree-ortho-node,
  #|  .ev-spotlight-toggle,
  #|  .ev-lens-tab,
  #|  .ev-badge-status,
  #|  .ev-meta-more,
  #|  .ev-rail,
  #|  .ev-kpi,
  #|  a.ev-dmap-card,
  #|  .ev-dmap-no,
  #|  .ev-dmap-ref,
  #|  li.ev-option,
  #|  .ev-verdict,
  #|  .ev-edge {
  #|    border-color: ButtonBorder;
  #|  }
  #|  .ev-kpi-alert,
  #|  .ev-option-rejected,
  #|  .ev-verdict-rejected,
  #|  .ev-edge-supersedes {
  #|    border-color: Mark;
  #|  }
  #|  .ev-option-adopted,
  #|  .ev-verdict-adopted,
  #|  .ev-edge-depends-on {
  #|    border-color: Highlight;
  #|  }
  #|  #ev-lens-1:checked ~ .ev-lens-bar-wrap label[for="ev-lens-1"],
  #|  #ev-lens-2:checked ~ .ev-lens-bar-wrap label[for="ev-lens-2"],
  #|  #ev-lens-3:checked ~ .ev-lens-bar-wrap label[for="ev-lens-3"],
  #|  #ev-lens-4:checked ~ .ev-lens-bar-wrap label[for="ev-lens-4"],
  #|  #ev-lens-5:checked ~ .ev-lens-bar-wrap label[for="ev-lens-5"] {
  #|    background-color: Highlight;
  #|    color: HighlightText;
  #|    border-top-color: Highlight;
  #|  }
  #|  th.ev-col-verdict {
  #|    border-top-color: Highlight;
  #|  }
  #|  .ev-verdict-badge {
  #|    background-color: Highlight;
  #|    color: HighlightText;
  #|  }
  #|  .ev-cell-weak,
  #|  .ev-unknowns-active,
  #|  .ev-audit-notice {
  #|    border-color: Mark;
  #|  }
  #|  .ev-pip-on,
  #|  .ev-flow-arrow,
  #|  .ev-dep-arrow {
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
  #|  .ev-tree-box,
  #|  .ev-flow-box,
  #|  .ev-flow-lane-bg,
  #|  .ev-dep-box,
  #|  .ev-metric-track {
  #|    fill: Canvas;
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-metric-seg,
  #|  .ev-metric-bar {
  #|    fill: Highlight;
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-tree-edge,
  #|  .ev-flow-edge,
  #|  .ev-dep-edge,
  #|  .ev-metric-axis,
  #|  .ev-metric-threshold {
  #|    stroke: CanvasText;
  #|  }
  #|  .ev-tree-box-label,
  #|  .ev-tree-box-note,
  #|  .ev-flow-box-label,
  #|  .ev-flow-box-note,
  #|  .ev-flow-lane-label,
  #|  .ev-flow-zone-label,
  #|  .ev-flow-edge-label,
  #|  .ev-metric-row-label,
  #|  .ev-metric-val-label,
  #|  .ev-metric-row-note,
  #|  .ev-metric-threshold-label,
  #|  .ev-dep-label,
  #|  .ev-dep-role,
  #|  .ev-dep-current-label,
  #|  .ev-dep-current-status {
  #|    fill: CanvasText;
  #|  }
  #|}
  #|
  #|@media print {
  #|  :root {
  #|    --ev-bg: #ffffff;
  #|  }
  #|  html,
  #|  body {
  #|    background-color: #ffffff;
  #|    color: #000000;
  #|  }
  #|  .ev-header {
  #|    background-color: #ffffff;
  #|    color: #000000;
  #|    border-bottom: 2px solid #000000;
  #|  }
  #|  .ev-header-inner {
  #|    max-width: none;
  #|    padding: 0 0 0.75rem;
  #|  }
  #|  .ev-title,
  #|  .ev-meta-bar,
  #|  .ev-date,
  #|  .ev-chip,
  #|  .ev-chip-label,
  #|  .ev-chip-ref,
  #|  .ev-meta-more,
  #|  .ev-meta-more > summary,
  #|  .ev-telemetry,
  #|  .ev-telemetry strong {
  #|    color: #000000;
  #|  }
  #|  .ev-badge-status {
  #|    background-color: #ffffff;
  #|    color: #000000;
  #|    border-color: #000000;
  #|  }
  #|  .ev-telemetry {
  #|    border-top-color: #000000;
  #|  }
  #|  .ev-lens-input,
  #|  .ev-spotlight-input,
  #|  .ev-lens-bar-wrap,
  #|  .ev-panel-toolbar,
  #|  .ev-spotlight-toggle,
  #|  .ev-rail {
  #|    display: none;
  #|  }
  #|  .ev-lens-layout,
  #|  .ev-lens-layout:has(> .ev-rail) {
  #|    grid-template-columns: minmax(0, 1fr);
  #|  }
  #|  .ev-main {
  #|    max-width: none;
  #|    padding: 0;
  #|  }
  #|  .ev-workpane {
  #|    border: 0;
  #|    background-color: #ffffff;
  #|  }
  #|  .ev-panel {
  #|    display: grid;
  #|    padding: 1rem 0;
  #|    border-bottom: 1px solid #000000;
  #|    animation: none;
  #|  }
  #|  .ev-panel:last-child {
  #|    border-bottom: 0;
  #|  }
  #|  .ev-quad,
  #|  #ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-dim,
  #|  #ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-focus,
  #|  #ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-risks,
  #|  #ev-spotlight-unknowns:checked ~ .ev-quad-grid .ev-quad-unknowns {
  #|    opacity: 1;
  #|    background-color: #ffffff;
  #|    box-shadow: none;
  #|  }
  #|  #ev-lens-1:checked ~ .ev-lens-panels .ev-panel-1,
  #|  #ev-lens-2:checked ~ .ev-lens-panels .ev-panel-2,
  #|  #ev-lens-3:checked ~ .ev-lens-panels .ev-panel-3,
  #|  #ev-lens-4:checked ~ .ev-lens-panels .ev-panel-4,
  #|  #ev-lens-5:checked ~ .ev-lens-panels .ev-panel-5 {
  #|    animation: none;
  #|  }
  #|  .ev-code-block {
  #|    background-color: #f5f5f5;
  #|    color: #000000;
  #|    border-color: #000000;
  #|  }
  #|  .ev-card,
  #|  .ev-kpi,
  #|  a.ev-dmap-card,
  #|  li.ev-option,
  #|  .ev-quad,
  #|  .ev-compare-figure,
  #|  .ev-tree-figure,
  #|  .ev-flow-figure,
  #|  .ev-metrics-figure,
  #|  .ev-dep-figure {
  #|    break-inside: avoid;
  #|  }
  #|  .ev-kpi,
  #|  a.ev-dmap-card,
  #|  li.ev-option,
  #|  .ev-option-adopted > .ev-option-head,
  #|  .ev-verdict,
  #|  .ev-edge,
  #|  .ev-dmap-ref {
  #|    background-color: #ffffff;
  #|    color: #000000;
  #|    border-color: #000000;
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
