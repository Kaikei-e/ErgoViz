///|
fn ascii_lower_cu(cu : Int32) -> Int32 {
  if cu >= 0x41 && cu <= 0x5a {
    cu + 32
  } else {
    cu
  }
}

///|
fn find_substr(haystack : String, needle : String, start : Int32) -> Int32 {
  let h_len = haystack.length()
  let n_len = needle.length()
  if n_len == 0 {
    return start
  }
  if start < 0 || n_len > h_len {
    return -1
  }
  let limit = h_len - n_len
  let mut i = start
  while i <= limit {
    let mut matched = true
    let mut j = 0
    while j < n_len {
      if haystack.code_unit_at(i + j) != needle.code_unit_at(j) {
        matched = false
        break
      }
      j += 1
    }
    if matched {
      return i
    }
    i += 1
  }
  -1
}

///|
fn find_substr_ci(haystack : String, needle : String, start : Int32) -> Int32 {
  let h_len = haystack.length()
  let n_len = needle.length()
  if n_len == 0 {
    return start
  }
  if start < 0 || n_len > h_len {
    return -1
  }
  let limit = h_len - n_len
  let mut i = start
  while i <= limit {
    let mut matched = true
    let mut j = 0
    while j < n_len {
      let a = ascii_lower_cu(haystack.code_unit_at(i + j).to_int())
      let b = ascii_lower_cu(needle.code_unit_at(j).to_int())
      if a != b {
        matched = false
        break
      }
      j += 1
    }
    if matched {
      return i
    }
    i += 1
  }
  -1
}

///|
fn contains_ci(haystack : String, needle : String) -> Bool {
  find_substr_ci(haystack, needle, 0) >= 0
}

///|
fn count_substr(haystack : String, needle : String) -> Int32 {
  let n_len = needle.length()
  if n_len == 0 {
    return 0
  }
  let mut count = 0
  let mut pos = 0
  while true {
    let found = find_substr(haystack, needle, pos)
    if found < 0 {
      break
    }
    count += 1
    pos = found + n_len
  }
  count
}

///|
fn slice_units(s : String, start : Int32, end : Int32) -> String {
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    let cu = s.code_unit_at(i).to_int()
    if cu >= 0xd800 && cu <= 0xdbff && i + 1 < end {
      let lo = s.code_unit_at(i + 1).to_int()
      if lo >= 0xdc00 && lo <= 0xdfff {
        let cp = 0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00)
        buf.write_char(cp.unsafe_to_char())
        i += 2
        continue
      }
    }
    buf.write_char(cu.unsafe_to_char())
    i += 1
  }
  buf.to_string()
}

///|
fn extract_between(
  haystack : String,
  open_tag : String,
  close_tag : String,
) -> String? {
  let start = find_substr(haystack, open_tag, 0)
  if start < 0 {
    return None
  }
  let body_start = start + open_tag.length()
  let end = find_substr(haystack, close_tag, body_start)
  if end < 0 {
    return None
  }
  Some(slice_units(haystack, body_start, end))
}

///|
fn body_of(html : String) -> String raise {
  match extract_between(html, "<body>", "</body>") {
    Some(body) => body
    None => fail("missing <body>...</body> in rendered HTML")
  }
}

///|
fn assert_valid_tag_attributes(
  tag : String,
  seen_ids : Array[String],
) -> Unit raise {
  if tag.has_prefix("</") || tag == "<!DOCTYPE html>" {
    return
  }
  let len = tag.length()
  // Skip '<' and tag name
  let mut i = 1
  while i < len {
    let cu = tag.code_unit_at(i).to_int()
    if cu == 0x20 || cu == 0x3e || cu == 0x2f {
      break
    }
    i += 1
  }
  while i < len {
    while i < len && tag.code_unit_at(i).to_int() == 0x20 {
      i += 1
    }
    if i >= len || tag.code_unit_at(i).to_int() == 0x3e {
      break
    }
    // Permit self-closing SVG tags such as <rect .../> and <line .../>.
    if tag.code_unit_at(i).to_int() == 0x2f &&
      i + 1 < len &&
      tag.code_unit_at(i + 1).to_int() == 0x3e {
      break
    }
    let name_start = i
    while i < len {
      let cu = tag.code_unit_at(i).to_int()
      if cu == 0x3d || cu == 0x20 || cu == 0x3e || cu == 0x2f {
        break
      }
      i += 1
    }
    let attr_name = slice_units(tag, name_start, i)
    if contains_ci(attr_name, "style") && attr_name.length() == 5 {
      fail("tag must not have inline style attribute: " + tag)
    }
    if attr_name.length() >= 2 &&
      ascii_lower_cu(attr_name.code_unit_at(0).to_int()) == 0x6f &&
      ascii_lower_cu(attr_name.code_unit_at(1).to_int()) == 0x6e {
      fail("tag must not have event handler attribute: " + attr_name)
    }
    if contains_ci(attr_name, "xlink:href") {
      fail("tag must not have xlink:href attribute: " + tag)
    }
    if i < len && tag.code_unit_at(i).to_int() == 0x3d {
      i += 1
      // Value MUST be double-quoted!
      if i >= len || tag.code_unit_at(i).to_int() != 0x22 {
        fail("attribute value must be double-quoted in tag: " + tag)
      }
      i += 1
      let close_quote = find_substr(tag, "\"", i)
      if close_quote < 0 {
        fail("unterminated double-quoted attribute value in tag: " + tag)
      }
      if attr_name == "id" {
        let id_val = slice_units(tag, i, close_quote)
        if id_val.is_empty() {
          fail("empty id attribute in tag: " + tag)
        }
        for existing in seen_ids {
          if existing == id_val {
            fail("duplicate HTML id attribute: " + id_val)
          }
        }
        seen_ids.push(id_val)
      }
      i = close_quote + 1
    } else if attr_name != "open" {
      fail("unexpected boolean attribute " + attr_name + " in tag: " + tag)
    }
  }
}

///|
fn assert_no_forbidden_patterns(html : String) -> Unit raise {
  let forbidden = [
    "style=\"", "style='", "<script", "<form", "<link", "<img", "<foreignobject",
    "xlink:href", "<use ", "<animate", "<set ", "javascript:", "data:", "vbscript:",
    "url(", "@import", "frame-ancestors", "sandbox", "report-uri", "<details name=",
    "<input", "<label", "ev-lens", "ev-kpi", "ev-dmap", "ev-quad", "ev-rail", "ev-dep-",
    "ev-chip",
  ]
  for pat in forbidden {
    if contains_ci(html, pat) {
      fail("output must not contain forbidden pattern: " + pat)
    }
  }
  // Parse every HTML/SVG tag and verify strict double-quoted attributes,
  // zero style/on* handlers, and 100% unique HTML id attributes.
  let seen_ids : Array[String] = []
  let len = html.length()
  let mut i = 0
  while i < len {
    if html.code_unit_at(i).to_int() == 0x3c {
      let tag_end = find_substr(html, ">", i + 1)
      assert_true(tag_end > i)
      let tag = slice_units(html, i, tag_end + 1)
      assert_valid_tag_attributes(tag, seen_ids)
      if tag == "<style>" {
        let style_end = find_substr(html, "</style>", tag_end + 1)
        assert_true(style_end > tag_end)
        i = style_end + 8
        continue
      }
      i = tag_end + 1
    } else {
      i += 1
    }
  }
}

///|
fn sample_frontmatter(
  title~ : String = "Adopt Zero-JS HTML Renderer",
  status~ : @ir.AdrStatus = @ir.AdrStatus::Proposed,
  depends_on~ : Array[String] = ["000003", "000005"],
  supersedes~ : Array[String] = ["000002"],
) -> @ir.Frontmatter {
  {
    title,
    date: "2026-12-05",
    status,
    affected_components: ["compiler", "docs"],
    tags: ["html", "csp"],
    depends_on,
    supersedes,
    extra_fields: [],
  }
}

///|
fn empty_audit() -> @ir.AuditSummary {
  {
    weak_cells: [],
    uncritical_verdicts: [],
    unknown_cell_count: 0,
    has_cons_tradeoffs: true,
  }
}

///|
fn minimal_doc(
  frontmatter~ : @ir.Frontmatter = sample_frontmatter(),
  sections~ : Array[@ir.Section] = [],
  compares~ : Array[@ir.CompareBlock] = [],
  trees~ : Array[@ir.TreeBlock] = [],
  flows~ : Array[@ir.FlowBlock] = [],
  metrics~ : Array[@ir.MetricsBlock] = [],
  unknowns~ : Array[@ir.Block] = [],
  unknown_items~ : Array[String] = [],
  revisit_thresholds~ : Array[@ir.Block] = [],
  pros~ : Array[@ir.Block] = [],
  cons_tradeoffs~ : Array[@ir.Block] = [],
  risks~ : Array[@ir.Block] = [],
  adr_refs~ : Array[String] = [],
  audit~ : @ir.AuditSummary = empty_audit(),
) -> @ir.DocumentIR {
  {
    frontmatter,
    doc_title_h1: Some(frontmatter.title),
    sections,
    compares,
    trees,
    flows,
    metrics,
    unknowns,
    unknown_items,
    revisit_thresholds,
    pros,
    cons_tradeoffs,
    risks,
    adr_refs,
    literal_refs: [],
    audit,
  }
}

///|
fn zero_pad_6(n : Int32) -> String {
  let s = n.to_string()
  let buf = StringBuilder(capacity=6)
  for i = s.length(); i < 6; i = i + 1 {
    buf.write_char('0')
  }
  buf.write_string(s)
  buf.to_string()
}

///|
test "escape_html_text and escape_html_attr escape all HTML special chars and preserve UTF-8" {
  assert_eq(
    @render.escape_html_text("a&b<c>d\"e'f"),
    "a&amp;b&lt;c&gt;d&quot;e&#39;f",
  )
  assert_eq(
    @render.escape_html_text("設計<script>&\"'日本語🚀𠮷"),
    "設計&lt;script&gt;&amp;&quot;&#39;日本語🚀𠮷",
  )
  assert_eq(
    @render.escape_html_attr("a&b<c>d\"e'f"),
    "a&amp;b&lt;c&gt;d&quot;e&#39;f",
  )
  assert_eq(
    @render.escape_html_attr("x\" onclick=\"alert(1)"),
    "x&quot; onclick=&quot;alert(1)",
  )
  assert_eq(
    @render.escape_html_attr("line1\nline2\r\t"),
    "line1&#10;line2&#13;&#9;",
  )
}

///|
test "is_allowed_url permits only https, http, mailto, and # fragment" {
  let allowed = [
    "https://example.com", "HTTPS://EXAMPLE.COM/path?a=1&b=2#top", "http://localhost:8080/test",
    "Http://Example.Org/doc", "mailto:team@example.com", "MAILTO:Dev@Example.COM?subject=ADR",
    "#decision", "#section-1", "#", "  https://example.com/trimmed  ", "\t#anchor\n",
  ]
  for url in allowed {
    assert_true(@render.is_allowed_url(url))
  }

  let disallowed = [
    "", "   ", "javascript:alert(1)", "JavaScript:alert(1)", "JAVASCRIPT:void(0)",
    "java\tscript:alert(1)", "java\nscript:alert(1)", "java\rscript:alert(1)", "java script:alert(1)",
    "\u{0000}https://example.com", "\u{0001}https://example.com", "\u{000b}https://example.com",
    "https:\t//example.com", "https://example.com\u{007f}", "https://example.com/\u{0007}",
    "data:text/html,<script>alert(1)</script>", "DATA:image/svg+xml,<svg/>", "vbscript:msgbox(1)",
    "file:///etc/passwd", "ftp://example.com/a", "//evil.example/path", "/relative/path",
    "relative.html", "https://", "http://", "https:example.com", "https://///evil",
    "https:// example.com", "https://exa mple.com/path", "https://\\evil.com", "mailto:",
    "mailto:   ", "mailto://evil", "#bad\tfrag", "#bad space", "https://example.com/hello world",
    "http://example.com/a b", "mailto:user@example.com?subject=hello world", "mailto:user@example.com?subject=x%0d%0aBcc:evil@example.com",
    "mailto:user@example.com?subject=x%0aBcc:evil@example.com", "mailto:user@example.com?subject=x%0DBcc:evil@example.com",
    "mailto:user@example.com?subject=x%0ABcc:evil@example.com",
  ]
  for url in disallowed {
    assert_false(@render.is_allowed_url(url))
  }
}

///|
test "builtin_stylesheet satisfies safety, palette, removed-prefix, and component selector contracts" {
  let css = @render.builtin_stylesheet()
  assert_true(css.length() > 0)

  // Forbidden CSS constructs
  assert_false(contains_ci(css, "prefers-color-scheme"))
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "@import"))
  assert_false(css.contains("</"))
  assert_false(contains_ci(css, "transition: all"))

  // Required light-only, print, forced-colors, and reduced-motion rules
  assert_true(css.contains("color-scheme: light"))
  assert_false(contains_ci(css, "color-scheme: light dark"))
  assert_true(css.contains("@media print"))
  assert_true(css.contains("forced-colors: active"))
  assert_true(css.contains("prefers-reduced-motion"))

  // Required Forest and Mineral palette tokens
  for
    token in [
      "#0d2621", "#0f766e", "#b45309", "#be123c", "#111c19", "#42544f", "#ffffff",
    ] {
    if !contains_ci(css, token) {
      fail("missing required palette token: " + token)
    }
  }

  // Removed class prefixes from the old console layout must not remain
  let removed_prefixes = [
    "ev-lens", "ev-kpi", "ev-unknowns-active", "ev-unknowns-clear", "ev-verdict-card",
    "ev-revisit-card", "ev-dmap", "ev-quad", "ev-spotlight", "ev-rail", "ev-evidence-index",
    "ev-telemetry", "ev-badge-status", "ev-chip", "ev-dep-", "ev-flow-svg", "ev-flow-fallback",
    "ev-flow-zone", "ev-flow-lane", "ev-flow-box", "ev-flow-gate", "ev-flow-arrow",
    "ev-flow-edge", "ev-options-summary", "ev-option-no", "ev-compare-ref",
  ]
  for removed in removed_prefixes {
    if contains_ci(css, removed) {
      fail("stylesheet must not contain removed class prefix: " + removed)
    }
  }

  // Required component selectors
  let required_selectors = [
    ".ev-lineage", ".ev-node", ".ev-title-xl", ".ev-edge", ".ev-open", ".ev-index",
    ".ev-section", ".ev-clause", ".ev-option", ".ev-ledger", ".ev-entry-gain", ".ev-track",
    ".ev-stage", ".ev-metric-stack", ".ev-metric-bar", ".ev-ref-table", ".ev-compare-table",
    ".ev-tree-svg", ".ev-lead-list", ".ev-md-table",
  ]
  for sel in required_selectors {
    if !css.contains(sel) {
      fail("missing required CSS selector: " + sel)
    }
  }
}

///|
test "render_html emits strict head with CSP meta as exact first child and matching SHA-256 hash" {
  let doc = minimal_doc()
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)

  let css = @render.builtin_stylesheet()
  let expected_hash = @crypto.sha256_utf8_base64(css)
  let expected_prefix = "<!DOCTYPE html><html lang=\"en\"><head><meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'none'; object-src 'none'; img-src 'none'; base-uri 'none'; form-action 'none'; style-src-elem 'sha256-\{expected_hash}'; style-src-attr 'none';\">"
  assert_true(html.has_prefix(expected_prefix))

  let csp_pos = find_substr(html, "http-equiv=\"Content-Security-Policy\"", 0)
  let charset_pos = find_substr(html, "<meta charset=\"utf-8\">", 0)
  let referrer_pos = find_substr(
    html, "<meta name=\"referrer\" content=\"no-referrer\">", 0,
  )
  let viewport_pos = find_substr(
    html, "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
    0,
  )
  let title_pos = find_substr(
    html, "<title>Adopt Zero-JS HTML Renderer</title>", 0,
  )
  let style_pos = find_substr(html, "<style>", 0)
  assert_true(csp_pos > 0)
  assert_true(csp_pos < charset_pos)
  assert_true(charset_pos < referrer_pos)
  assert_true(referrer_pos < viewport_pos)
  assert_true(viewport_pos < title_pos)
  assert_true(title_pos < style_pos)

  assert_eq(count_substr(html, "<style>"), 1)
  assert_eq(count_substr(html, "</style>"), 1)
  match extract_between(html, "<style>", "</style>") {
    Some(inner_css) => {
      assert_eq(inner_css, css)
      assert_eq(@crypto.sha256_utf8_base64(inner_css), expected_hash)
    }
    None => fail("missing <style>...</style> block")
  }
}

///|
test "render_html detects html lang deterministically from Hiragana and Katakana" {
  let en_html = @render.render_html(
    minimal_doc(frontmatter=sample_frontmatter(title="Pure ASCII Title")),
    @ir.RenderOptions::default(),
  )
  assert_true(en_html.has_prefix("<!DOCTYPE html><html lang=\"en\"><head>"))

  let ja_title_html = @render.render_html(
    minimal_doc(frontmatter=sample_frontmatter(title="設計を採用する")),
    @ir.RenderOptions::default(),
  )
  assert_true(
    ja_title_html.has_prefix("<!DOCTYPE html><html lang=\"ja\"><head>"),
  )

  let ja_heading_html = @render.render_html(
    minimal_doc(frontmatter=sample_frontmatter(title="English Title"), sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "コンテキスト",
        blocks: [],
      },
    ]),
    @ir.RenderOptions::default(),
  )
  assert_true(
    ja_heading_html.has_prefix("<!DOCTYPE html><html lang=\"ja\"><head>"),
  )

  // Kanji-only title and heading without Hiragana/Katakana resolves to "en".
  let kanji_only_html = @render.render_html(
    minimal_doc(frontmatter=sample_frontmatter(title="設計方針"), sections=[
      { kind: @ir.SectionKind::Decision, heading: "決定", blocks: [], },
    ]),
    @ir.RenderOptions::default(),
  )
  assert_true(
    kanji_only_html.has_prefix("<!DOCTYPE html><html lang=\"en\"><head>"),
  )
}

///|
test "render_html neutralizes XSS and RAWTEXT style breakout payloads across all slots" {
  let payload = "</style><script>alert(1)</script><img src=x onerror=alert(1)>\" onclick=\"evil()"
  let fm : @ir.Frontmatter = {
    title: "Title " + payload,
    date: "2026-12-05" + payload,
    status: @ir.AdrStatus::Accepted,
    affected_components: ["comp-" + payload],
    tags: ["tag-" + payload],
    depends_on: ["000001" + payload],
    supersedes: ["000002" + payload],
    extra_fields: [],
  }
  let cmp : @ir.CompareBlock = {
    options: [
      { key: "a", label: "OptA " + payload, },
      { key: "b", label: "OptB", },
    ],
    criteria: [
      {
        name: "Crit " + payload,
        ratings: [@ir.CompareRating::High("高"), @ir.CompareRating::Low("低")],
      },
    ],
    verdict: "a",
    verdict_index: 0,
    span: { line: 10, col: 1, },
  }
  let compact_tree : @ir.TreeBlock = {
    title: "T<&>\"'",
    children: [
      {
        label: "A<script>",
        note: Some("N\"'&"),
        children: [{ label: "B</style>", note: None, children: [], }],
      },
    ],
    span: { line: 20, col: 1, },
  }
  let large_tree : @ir.TreeBlock = {
    title: "Large " + payload,
    children: [
      {
        label: "Branch " + payload,
        note: Some("Note " + payload),
        children: [{ label: "Leaf " + payload, note: None, children: [], }],
      },
    ],
    span: { line: 30, col: 1, },
  }
  let flow : @ir.FlowBlock = {
    title: "F<script>&\"'",
    lanes: [{ id: "l1", label: "Lane<x>", }],
    steps: [
      {
        id: "s1",
        label: "S1<img x>",
        lane: Some("l1"),
        note: Some("Note\"&"),
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
      {
        id: "s2",
        label: "S2</style>",
        lane: Some("l1"),
        note: None,
        kind: @ir.FlowStepKind::End,
        zone: @ir.FlowZone::Irreversible,
      },
    ],
    edges: [{ from: "s1", to: "s2", label: Some("e<1>"), }],
    span: { line: 35, col: 1, },
  }
  let mb : @ir.MetricsBlock = {
    title: "M " + payload,
    unit: Some("u<x>"),
    breakdown: [
      {
        label: "Seg " + payload,
        value_milli: 5000L,
        raw_value: "5",
        tone: @ir.MetricTone::Ok,
      },
    ],
    bars: [
      {
        label: "Bar " + payload,
        value: @ir.MetricBarValue::Single(value_milli=10000L, raw="10"),
        note: Some("BNote " + payload),
        tone: @ir.MetricTone::Accent,
      },
    ],
    threshold: Some({
      value_milli: 20000L,
      raw_value: "20",
      label: Some("Thr " + payload),
    }),
    span: { line: 38, col: 1, },
  }
  let sec : @ir.Section = {
    kind: @ir.SectionKind::Decision,
    heading: "Decision " + payload,
    blocks: [
      @ir.Block::Paragraph([
        @ir.Inline::Text(payload),
        @ir.Inline::Code(payload),
        @ir.Inline::AdrRef(payload),
      ]),
      @ir.Block::CodeBlock(lang=payload, code=payload),
      @ir.Block::Table(headers=[[@ir.Inline::Text(payload)]], rows=[
        [[@ir.Inline::Text(payload)]],
      ]),
      @ir.Block::Compare(cmp),
      @ir.Block::Tree(compact_tree),
      @ir.Block::Tree(large_tree),
      @ir.Block::Flow(flow),
      @ir.Block::Metrics(mb),
    ],
  }
  let doc = minimal_doc(
    frontmatter=fm,
    sections=[sec],
    compares=[cmp],
    trees=[compact_tree, large_tree],
    flows=[flow],
    metrics=[mb],
    unknowns=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    unknown_items=[payload],
    revisit_thresholds=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    pros=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    cons_tradeoffs=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    risks=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    adr_refs=["000009" + payload],
  )
  let html = @render.render_html(doc, { expand_all: true, })
  assert_no_forbidden_patterns(html)
  assert_eq(count_substr(html, "<style>"), 1)
  assert_eq(count_substr(html, "</style>"), 1)
  match extract_between(html, "<style>", "</style>") {
    Some(inner_css) => assert_eq(inner_css, @render.builtin_stylesheet())
    None => fail("missing <style> block")
  }
  let body = body_of(html)
  let escaped_payload = "&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;&lt;img src=x onerror=alert(1)&gt;&quot; onclick=&quot;evil()"
  assert_true(body.contains(escaped_payload))
  assert_false(body.contains("<script>"))
  assert_false(body.contains("<img "))
  assert_false(body.contains("onclick=\"evil()"))
  assert_true(body.contains("Crit " + escaped_payload))
  assert_true(body.contains("Thr " + escaped_payload))
  assert_true(body.contains("A&lt;script&gt;"))
  assert_true(body.contains("N&quot;&#39;&amp;"))
  assert_true(body.contains("B&lt;/style&gt;"))
  assert_true(body.contains("Lane&lt;x&gt;"))
  assert_true(body.contains("S1&lt;img x&gt;"))
  assert_true(body.contains("e&lt;1&gt;"))
  assert_true(body.contains("u&lt;x&gt;"))
}

///|
test "render_html enforces URL scheme allowlist and sanitizes blocked links to plain text" {
  let sec : @ir.Section = {
    kind: @ir.SectionKind::Context,
    heading: "Context",
    blocks: [
      @ir.Block::Paragraph([
        @ir.Inline::Link(
          text=[@ir.Inline::Text("Docs")],
          url="https://example.com/spec?a=1&b=2",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("HTTP")],
          url="http://example.org",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("Email")],
          url="mailto:dev@example.com",
        ),
        @ir.Inline::Link(
          text=[
            @ir.Inline::Text("Jump "),
            @ir.Inline::Link(
              text=[@ir.Inline::Text("nested")],
              url="https://nested.example",
            ),
          ],
          url="#decision",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("BadJS")],
          url="javascript:alert(1)",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("BadMixedCase")],
          url="JavaScript:alert(2)",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("BadTab")],
          url="java\tscript:alert(3)",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Strong([@ir.Inline::Text("BadData")])],
          url="data:text/html,<script>alert(1)</script>",
        ),
        @ir.Inline::Link(
          text=[@ir.Inline::Text("BadVBS")],
          url="vbscript:msgbox(1)",
        ),
      ]),
    ],
  }
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[sec],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  let main_html = match
    extract_between(body, "<main class=\"ev-main\">", "</main>") {
    Some(m) => m
    None => fail("missing <main class=\"ev-main\">")
  }

  assert_true(
    main_html.contains(
      "href=\"https://example.com/spec?a=1&amp;b=2\" rel=\"noopener noreferrer\">Docs</a>",
    ),
  )
  assert_true(
    main_html.contains(
      "href=\"http://example.org\" rel=\"noopener noreferrer\">HTTP</a>",
    ),
  )
  assert_true(
    main_html.contains(
      "href=\"mailto:dev@example.com\" rel=\"noopener noreferrer\">Email</a>",
    ),
  )
  assert_true(main_html.contains("href=\"#decision\">Jump nested</a>"))

  assert_true(
    main_html.contains("<span class=\"ev-blocked-link\">BadJS</span>"),
  )
  assert_true(
    main_html.contains("<span class=\"ev-blocked-link\">BadMixedCase</span>"),
  )
  assert_true(
    main_html.contains("<span class=\"ev-blocked-link\">BadTab</span>"),
  )
  assert_true(
    main_html.contains("<span class=\"ev-blocked-link\">BadData</span>"),
  )
  assert_true(
    main_html.contains("<span class=\"ev-blocked-link\">BadVBS</span>"),
  )
  // Each section renders once: exactly 4 safe links inside <main>.
  assert_eq(count_substr(main_html, "<a "), 4)

  // A document with ONLY disallowed links must emit zero <a> tags in <main>.
  let blocked_only = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "Context",
        blocks: [
          @ir.Block::Paragraph([
            @ir.Inline::Link(
              text=[@ir.Inline::Text("Unsafe")],
              url="javascript:alert(1)",
            ),
          ]),
        ],
      },
    ],
  )
  let blocked_html = @render.render_html(
    blocked_only,
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(blocked_html)
  let blocked_main = match
    extract_between(
      body_of(blocked_html),
      "<main class=\"ev-main\">",
      "</main>",
    ) {
    Some(m) => m
    None => fail("missing <main class=\"ev-main\"> in blocked_only")
  }
  assert_eq(count_substr(blocked_main, "<a "), 0)
  assert_true(
    blocked_main.contains("<span class=\"ev-blocked-link\">Unsafe</span>"),
  )
}

///|
test "render_html renders 2-column bold-lead lists and wraps nested tables in ev-table-scroll" {
  let nested_table = @ir.Block::Table(
    headers=[[@ir.Inline::Text("Tool")], [@ir.Inline::Text("Result")]],
    rows=[[[@ir.Inline::Text("Go")], [@ir.Inline::Text("Pass")]]],
  )
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        @ir.Block::BulletList([
          {
            inlines: [
              @ir.Inline::Strong([@ir.Inline::Text("単一バイナリ：")]),
              @ir.Inline::Text("外部依存なしで配布する。"),
            ],
            children: [],
          },
          {
            inlines: [@ir.Inline::Strong([@ir.Inline::Text("Matrix:")])],
            children: [nested_table],
          },
          { inlines: [@ir.Inline::Text("Plain fallback row.")], children: [], },
        ]),
        // Single-item bold-lead list stays a normal compact <ul>.
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Solo:")]),
            @ir.Inline::Text("Not converted to 2-col table."),
          ]),
        ]),
        // Over-width bold lead (> 40 units) stays a normal <ul>.
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([
              @ir.Inline::Text(
                "This bold lead phrase is definitely way longer than forty display width units:",
              ),
            ]),
            @ir.Inline::Text("Body text."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("NoDelimiter")]),
            @ir.Inline::Text(" Body text."),
          ]),
        ]),
      ],
    },
  ])
  let html = @render.render_html(doc, { expand_all: true, })
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  // Only the qualifying list gets ev-lead-list and every block renders once.
  assert_eq(count_substr(body, "<ul class=\"ev-list ev-lead-list\">"), 1)
  assert_eq(count_substr(body, "<div class=\"ev-lead-key\">"), 2)
  assert_true(body.contains("ev-lead-row ev-lead-row-plain"))
  assert_true(
    body.contains(
      "<div class=\"ev-lead-val\"><div class=\"ev-table-scroll\"><table class=\"ev-md-table\">",
    ),
  )
  assert_eq(
    count_substr(
      body, "<div class=\"ev-table-scroll\"><table class=\"ev-md-table\">",
    ),
    1,
  )
}

///|
test "render_html renders ev-compare semantic table, dual-encoded pips, and exclusive audit signals" {
  let cmp_jp : @ir.CompareBlock = {
    options: [
      { key: "opt_a", label: "方式A", },
      { key: "opt_b", label: "方式B", },
    ],
    criteria: [
      {
        name: "安全性",
        ratings: [@ir.CompareRating::High("高"), @ir.CompareRating::Mid("中")],
      },
      {
        name: "実装コスト",
        ratings: [@ir.CompareRating::Low("低"), @ir.CompareRating::High("高")],
      },
      {
        name: "将来互換",
        ratings: [@ir.CompareRating::Unknown, @ir.CompareRating::Mid("mid")],
      },
    ],
    verdict: "opt_a",
    verdict_index: 0,
    span: { line: 12, col: 1, },
  }
  // Weak cells present AND uncritical_verdicts also populated for compare 0:
  // pre-attentive budget MUST suppress ev-audit-notice inside compare 0!
  let doc_weak = minimal_doc(
    compares=[cmp_jp],
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [@ir.Block::Compare(cmp_jp)],
      },
    ],
    audit={
      weak_cells: [
        {
          compare_index: 0,
          criterion_index: 1,
          criterion_name: "実装コスト",
          verdict_rating: @ir.CompareRating::Low("低"),
          reason: "low_rating",
        },
        {
          compare_index: 0,
          criterion_index: 2,
          criterion_name: "将来互換",
          verdict_rating: @ir.CompareRating::Unknown,
          reason: "unknown_rating",
        },
      ],
      uncritical_verdicts: [
        { compare_index: 0, verdict_key: "opt_a", verdict_label: "方式A", },
      ],
      unknown_cell_count: 1,
      has_cons_tradeoffs: false,
    },
  )
  let html_weak = @render.render_html(doc_weak, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_weak)
  let body_weak = body_of(html_weak)

  assert_true(
    body_weak.contains("<figure class=\"ev-compare-figure\" id=\"ev-cmp-1\">"),
  )
  assert_eq(count_substr(body_weak, "<table class=\"ev-compare-table\">"), 1)
  assert_true(body_weak.contains("<caption "))
  assert_true(body_weak.contains("<thead>"))
  assert_true(body_weak.contains("<tbody>"))
  assert_true(body_weak.contains("<th scope=\"col\""))
  assert_true(body_weak.contains("<th scope=\"row\""))
  assert_true(body_weak.contains("ev-col-verdict"))
  assert_true(body_weak.contains("Recommended"))
  assert_eq(count_substr(body_weak, "ev-cell-weak"), 2)
  assert_false(body_weak.contains("ev-audit-notice"))

  // Header links recommended option, weak rating, and unknown cell to #ev-cmp-1
  assert_true(
    body_weak.contains(
      "<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-1\">方式A</a></p>",
    ),
  )
  assert_true(body_weak.contains("<div class=\"ev-open ev-open-weak\">"))
  assert_true(body_weak.contains("実装コスト: 低"))
  assert_true(body_weak.contains("1 cell rated ? in the comparison"))

  // Dual-encoded pips: 6 cells = 2 High (6 on), 2 Mid (4 on, 2 off), 1 Low (1 on, 2 off), 1 Unknown (3 unknown)
  assert_eq(
    count_substr(
      body_weak, "<svg class=\"ev-pips\" width=\"44\" height=\"12\" viewBox=\"0 0 44 12\" aria-hidden=\"true\">",
    ),
    6,
  )
  assert_eq(count_substr(body_weak, "class=\"ev-pip-on\""), 11)
  assert_eq(count_substr(body_weak, "class=\"ev-pip-off\""), 4)
  assert_eq(count_substr(body_weak, "class=\"ev-pip-unknown\""), 3)
  assert_true(body_weak.contains("<span class=\"ev-rating-label\">高</span>"))
  assert_true(body_weak.contains("<span class=\"ev-rating-label\">中</span>"))
  assert_true(body_weak.contains("<span class=\"ev-rating-label\">低</span>"))
  assert_true(body_weak.contains("<span class=\"ev-rating-label\">?</span>"))
  assert_true(body_weak.contains("<span class=\"ev-rating-label\">mid</span>"))

  // Case 2: Multiple compare blocks — compare 0 has weak cell, compare 1 has uncritical verdict
  let cmp_en : @ir.CompareBlock = {
    options: [
      { key: "a", label: "Pure WASM", },
      { key: "b", label: "JS Bundle", },
    ],
    criteria: [
      {
        name: "Determinism",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Low("low"),
        ],
      },
    ],
    verdict: "a",
    verdict_index: 0,
    span: { line: 40, col: 1, },
  }
  let doc_mixed = minimal_doc(
    compares=[cmp_jp, cmp_en],
    sections=[
      {
        kind: @ir.SectionKind::Alternatives,
        heading: "Alternatives",
        blocks: [@ir.Block::Compare(cmp_jp), @ir.Block::Compare(cmp_en)],
      },
    ],
    audit={
      weak_cells: [
        {
          compare_index: 0,
          criterion_index: 1,
          criterion_name: "実装コスト",
          verdict_rating: @ir.CompareRating::Low("低"),
          reason: "low_rating",
        },
      ],
      uncritical_verdicts: [
        { compare_index: 1, verdict_key: "a", verdict_label: "Pure WASM", },
      ],
      unknown_cell_count: 1,
      has_cons_tradeoffs: false,
    },
  )
  let html_mixed = @render.render_html(doc_mixed, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_mixed)
  let body_mixed = body_of(html_mixed)
  assert_true(
    body_mixed.contains("<figure class=\"ev-compare-figure\" id=\"ev-cmp-1\">"),
  )
  assert_true(
    body_mixed.contains("<figure class=\"ev-compare-figure\" id=\"ev-cmp-2\">"),
  )
  assert_eq(count_substr(body_mixed, "<table class=\"ev-compare-table\">"), 2)
  assert_eq(count_substr(body_mixed, "ev-cell-weak"), 1)
  assert_eq(
    count_substr(body_mixed, "<aside class=\"ev-audit-notice\" role=\"note\">"),
    1,
  )
  assert_true(body_mixed.contains("Pure WASM"))
  assert_true(body_mixed.contains("Cons / Tradeoffs"))
  assert_true(
    body_mixed.contains("<span class=\"ev-rating-label\">high</span>"),
  )
  assert_true(body_mixed.contains("<span class=\"ev-rating-label\">low</span>"))
  assert_true(body_mixed.contains("実装コスト: 低"))
  assert_true(
    body_mixed.contains("Every criterion rates the recommended option highest"),
  )
}

///|
test "render_html renders all 3 ev-tree branches: flat list, compact SVG, and large ortho tree" {
  let flat_tree : @ir.TreeBlock = {
    title: "Pipeline Stages",
    children: [
      { label: "Parse", note: Some("Layer 1"), children: [], },
      { label: "Render", note: None, children: [], },
    ],
    span: { line: 10, col: 1, },
  }
  let compact_tree : @ir.TreeBlock = {
    title: "Compiler",
    children: [
      {
        label: "Layer 1",
        note: Some("Validate"),
        children: [{ label: "IR", note: None, children: [], }],
      },
      { label: "Layer 2", note: None, children: [], },
    ],
    span: { line: 20, col: 1, },
  }
  let second_compact : @ir.TreeBlock = {
    title: "Targets",
    children: [
      {
        label: "WASM",
        note: None,
        children: [{ label: "Linear", note: None, children: [], }],
      },
    ],
    span: { line: 30, col: 1, },
  }
  // Long Japanese label exceeds max_label_units (24) -> HTML+CSS orthogonal connector tree
  let long_jp_tree : @ir.TreeBlock = {
    title: "詳細アーキテクチャ構成",
    children: [
      {
        label: "非常に長い日本語ノード名でインラインSVG上限を超過させるテストケース",
        note: Some("補足説明テキスト"),
        children: [
          {
            label: "子ノードの実装詳細と決定論保証",
            note: None,
            children: [],
          },
        ],
      },
    ],
    span: { line: 40, col: 1, },
  }

  // 1. Flat list branch
  let html_flat = @render.render_html(
    minimal_doc(
      sections=[
        {
          kind: @ir.SectionKind::Decision,
          heading: "Decision",
          blocks: [@ir.Block::Tree(flat_tree)],
        },
      ],
      trees=[flat_tree],
    ),
    { expand_all: true, },
  )
  assert_no_forbidden_patterns(html_flat)
  let body_flat = body_of(html_flat)
  assert_true(
    body_flat.contains(
      "<figure class=\"ev-figure ev-tree-figure ev-tree-flat\">",
    ),
  )
  assert_true(
    body_flat.contains(
      "<figcaption class=\"ev-figure-caption\">Pipeline Stages</figcaption>",
    ),
  )
  assert_true(body_flat.contains("<ul class=\"ev-flat-list\">"))
  assert_true(body_flat.contains("Layer 1"))
  assert_false(body_flat.contains("<svg class=\"ev-tree-svg\""))
  assert_false(body_flat.contains("ev-tree-ortho"))

  // 2. Compact inline SVG branch (2 trees rendered once each with unique IDs)
  let html_compact = @render.render_html(
    minimal_doc(
      frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
      sections=[
        {
          kind: @ir.SectionKind::Decision,
          heading: "Decision",
          blocks: [
            @ir.Block::Tree(compact_tree),
            @ir.Block::Tree(second_compact),
          ],
        },
      ],
      trees=[compact_tree, second_compact],
    ),
    { expand_all: true, },
  )
  assert_no_forbidden_patterns(html_compact)
  let body_compact = body_of(html_compact)
  assert_true(
    body_compact.contains(
      "<figure class=\"ev-figure ev-tree-figure ev-tree-compact\">",
    ),
  )
  assert_true(body_compact.contains("<div class=\"ev-svg-scroll\">"))
  assert_eq(count_substr(body_compact, "<svg class=\"ev-tree-svg\""), 2)
  assert_true(body_compact.contains("role=\"img\""))
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-1 ev-tree-desc-1\""),
  )
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-2 ev-tree-desc-2\""),
  )
  assert_true(
    body_compact.contains("<title id=\"ev-tree-title-1\">Compiler</title>"),
  )
  assert_true(body_compact.contains("<desc id=\"ev-tree-desc-1\">"))
  let expected_layout = @layout.layout_compact_tree({
    label: "Compiler",
    note: None,
    children: [
      {
        label: "Layer 1",
        note: Some("Validate"),
        children: [{ label: "IR", note: None, children: [], }],
      },
      { label: "Layer 2", note: None, children: [], },
    ],
  })
  let expected_vb = "viewBox=\"0 0 \{expected_layout.width} \{expected_layout.height}\""
  assert_true(body_compact.contains(expected_vb))
  assert_true(body_compact.contains("width=\"\{expected_layout.width}\""))
  assert_true(body_compact.contains("height=\"\{expected_layout.height}\""))
  assert_true(body_compact.contains("<line "))
  assert_true(body_compact.contains("rx=\"6\" ry=\"6\""))
  assert_true(body_compact.contains("<text "))
  assert_true(body_compact.contains("Validate"))
  assert_false(body_compact.contains("ev-tree-ortho"))

  // 3. Large / long Japanese HTML+CSS orthogonal connector tree branch
  let html_large = @render.render_html(
    minimal_doc(
      sections=[
        {
          kind: @ir.SectionKind::Decision,
          heading: "Decision",
          blocks: [@ir.Block::Tree(long_jp_tree)],
        },
      ],
      trees=[long_jp_tree],
    ),
    { expand_all: true, },
  )
  assert_no_forbidden_patterns(html_large)
  let body_large = body_of(html_large)
  assert_true(
    body_large.contains(
      "<figure class=\"ev-figure ev-tree-figure ev-tree-large\">",
    ),
  )
  assert_true(body_large.contains("<ul class=\"ev-tree-ortho\">"))
  assert_true(
    body_large.contains(
      "非常に長い日本語ノード名でインラインSVG上限を超過させるテストケース",
    ),
  )
  assert_true(body_large.contains("補足説明テキスト"))
  assert_false(body_large.contains("<svg class=\"ev-tree-svg\""))
}

///|
test "render_html supports Zero-JS details progressive disclosure and expand_all flag" {
  let seven_ids = [
    "000001", "000002", "000003", "000004", "000005", "000006", "000007",
  ]
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=seven_ids, supersedes=[]),
    sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "Context",
        blocks: [
          @ir.Block::Paragraph([@ir.Inline::Text("First")]),
          @ir.Block::OrderedList([
            {
              inlines: [@ir.Inline::Text("Step 1")],
              children: [
                @ir.Block::BulletList([
                  @ir.ListItem::simple([@ir.Inline::Text("Detail A")]),
                ]),
              ],
            },
          ]),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("Subheading One")],
            raw_text="Subheading One",
          ),
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("Subheading Two")],
            raw_text="Subheading Two",
          ),
        ],
      },
      {
        kind: @ir.SectionKind::Consequences,
        heading: "Consequences",
        blocks: [],
      },
    ],
  )
  let html_default = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_default)
  let body_default = body_of(html_default)
  assert_eq(count_substr(body_default, "<details "), 2)
  assert_eq(count_substr(body_default, "<details class=\"ev-meta-more\">"), 1)
  assert_eq(count_substr(body_default, "<details class=\"ev-index-more\">"), 1)
  assert_eq(count_substr(body_default, " open>"), 0)
  assert_true(
    body_default.contains(
      "<ol class=\"ev-list ev-list-ordered\"><li id=\"ev-s1-b2-i1\">Step 1<ul class=\"ev-list\"><li>Detail A</li></ul></li></ol>",
    ),
  )

  // Summary must never contain interactive <a> or <button>
  let mut search_pos = 0
  while true {
    let s_start = find_substr(body_default, "<summary", search_pos)
    if s_start < 0 {
      break
    }
    let s_end = find_substr(body_default, "</summary>", s_start)
    assert_true(s_end > s_start)
    let summary_inner = slice_units(body_default, s_start, s_end)
    assert_false(contains_ci(summary_inner, "<a "))
    assert_false(contains_ci(summary_inner, "<button"))
    search_pos = s_end + 10
  }

  let html_expanded = @render.render_html(doc, { expand_all: true, })
  assert_no_forbidden_patterns(html_expanded)
  let body_expanded = body_of(html_expanded)
  assert_eq(count_substr(body_expanded, "<details "), 2)
  assert_eq(
    count_substr(body_expanded, "<details class=\"ev-meta-more\" open>"),
    1,
  )
  assert_eq(
    count_substr(body_expanded, "<details class=\"ev-index-more\" open>"),
    1,
  )
  // Every <details> tag must carry `open` when expand_all is true.
  let mut d_pos = 0
  while true {
    let d_start = find_substr(body_expanded, "<details", d_pos)
    if d_start < 0 {
      break
    }
    let d_end = find_substr(body_expanded, ">", d_start)
    assert_true(d_end > d_start)
    let d_tag = slice_units(body_expanded, d_start, d_end + 1)
    assert_true(d_tag.contains(" open>"))
    d_pos = d_end + 1
  }
}

///|
test "render_html is strictly deterministic across repeated invocations" {
  let cmp : @ir.CompareBlock = {
    options: [
      { key: "wasm", label: "Linear WASM", },
      { key: "gc", label: "WasmGC", },
    ],
    criteria: [
      {
        name: "Portability",
        ratings: [@ir.CompareRating::High("高"), @ir.CompareRating::Mid("中")],
      },
    ],
    verdict: "wasm",
    verdict_index: 0,
    span: { line: 10, col: 1, },
  }
  let tree : @ir.TreeBlock = {
    title: "Pipeline",
    children: [
      {
        label: "Parser",
        note: None,
        children: [{ label: "IR", note: None, children: [], }],
      },
      { label: "Renderer", note: Some("Zero-JS"), children: [], },
    ],
    span: { line: 20, col: 1, },
  }
  let doc = minimal_doc(compares=[cmp], trees=[tree], sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        @ir.Block::Paragraph([
          @ir.Inline::Text("Core "),
          @ir.Inline::Strong([@ir.Inline::Text("contract")]),
          @ir.Inline::Text(" "),
          @ir.Inline::Emphasis([@ir.Inline::Text("details")]),
          @ir.Inline::Text(" "),
          @ir.Inline::AdrRef("000005"),
        ]),
        @ir.Block::Compare(cmp),
        @ir.Block::Tree(tree),
      ],
    },
  ])
  let first = @render.render_html(doc, @ir.RenderOptions::default())
  let second = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(first)
  assert_true(first.length() > 500)
  assert_eq(first, second)
  assert_eq(
    @crypto.sha256_utf8_base64(first),
    @crypto.sha256_utf8_base64(second),
  )
}

///|
test "render_html handles tree size/depth fallbacks, unknown-cell-only salience, and block edge cases" {
  // Depth-5 tree exceeds max_depth (4) -> ortho tree
  let deep_tree : @ir.TreeBlock = {
    title: "D0",
    children: [
      {
        label: "D1",
        note: None,
        children: [
          {
            label: "D2",
            note: None,
            children: [
              {
                label: "D3",
                note: None,
                children: [
                  {
                    label: "D4",
                    note: None,
                    children: [{ label: "D5", note: None, children: [], }],
                  },
                ],
              },
            ],
          },
        ],
      },
    ],
    span: { line: 5, col: 1, },
  }
  let deep_html = @render.render_html(
    minimal_doc(
      sections=[
        {
          kind: @ir.SectionKind::Decision,
          heading: "Decision",
          blocks: [@ir.Block::Tree(deep_tree)],
        },
      ],
      trees=[deep_tree],
    ),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(deep_html)
  let deep_body = body_of(deep_html)
  assert_true(
    deep_body.contains(
      "<figure class=\"ev-figure ev-tree-figure ev-tree-large\">",
    ),
  )
  assert_true(deep_body.contains("<ul class=\"ev-tree-ortho\">"))
  assert_false(deep_body.contains("<svg class=\"ev-tree-svg\""))

  // Unknown-cell-only salience (no explicit narrative unknowns, 2 `?` cells)
  let cell_unknown_html = @render.render_html(
    minimal_doc(audit={
      weak_cells: [],
      uncritical_verdicts: [],
      unknown_cell_count: 2,
      has_cons_tradeoffs: true,
    }),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(cell_unknown_html)
  let cell_unknown_body = body_of(cell_unknown_html)
  assert_true(
    cell_unknown_body.contains("<div class=\"ev-open ev-open-unknowns\">"),
  )
  assert_true(
    cell_unknown_body.contains("<span class=\"ev-open-count\">2</span>"),
  )
  assert_true(cell_unknown_body.contains("2 cells rated ? in the comparison"))

  // Heading level clamping, empty inline heading fallback, code block without lang,
  // pipe table, and Other section rendered first when Decision is absent.
  let edge_doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Other("Appendix"),
      heading: "Appendix",
      blocks: [
        @ir.Block::Heading(level=1, text=[], raw_text="Clamped Low"),
        @ir.Block::Heading(
          level=7,
          text=[@ir.Inline::Text("Clamped High")],
          raw_text="Clamped High",
        ),
        @ir.Block::CodeBlock(lang="", code="plain code"),
        @ir.Block::Table(
          headers=[[@ir.Inline::Text("Key")], [@ir.Inline::Text("Val")]],
          rows=[[[@ir.Inline::Text("K1")], [@ir.Inline::Code("V1")]]],
        ),
      ],
    },
  ])
  let edge_html = @render.render_html(edge_doc, { expand_all: true, })
  assert_no_forbidden_patterns(edge_html)
  let edge_body = body_of(edge_html)
  assert_true(
    edge_body.contains(
      "<section class=\"ev-section ev-section-other\"><h2 class=\"ev-section-title\" id=\"ev-s1\">Appendix</h2>",
    ),
  )
  assert_true(
    edge_body.contains("<h2 class=\"ev-heading ev-h2\">Clamped Low</h2>"),
  )
  assert_true(
    edge_body.contains("<h6 class=\"ev-heading ev-h6\">Clamped High</h6>"),
  )
  assert_true(
    edge_body.contains(
      "<pre class=\"ev-code-block\"><code>plain code</code></pre>",
    ),
  )
  assert_true(edge_body.contains("<table class=\"ev-md-table\">"))
  assert_true(edge_body.contains("<code class=\"ev-inline-code\">V1</code>"))
  assert_eq(count_substr(edge_body, "<h1"), 1)
}

///|
test "render_html renders AdrStatus::Custom with effect class and XSS escaping" {
  let draft_doc = minimal_doc(
    frontmatter=sample_frontmatter(status=@ir.AdrStatus::Custom("draft")),
  )
  let draft_html = @render.render_html(draft_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(draft_html)
  let draft_body = body_of(draft_html)
  assert_true(
    draft_body.contains("<header class=\"ev-lineage ev-is-proposed\">"),
  )
  assert_true(
    draft_body.contains(
      "<p class=\"ev-state\"><strong class=\"ev-state-word\">draft</strong><span class=\"ev-state-note\">Not binding yet</span></p>",
    ),
  )

  let xss_status = "\" onclick=\"alert(1)\"><script>evil()</script>"
  let xss_doc = minimal_doc(
    frontmatter=sample_frontmatter(status=@ir.AdrStatus::Custom(xss_status)),
  )
  let xss_html = @render.render_html(xss_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(xss_html)
  let xss_body = body_of(xss_html)
  assert_true(xss_body.contains("<header class=\"ev-lineage ev-is-other\">"))
  assert_true(
    xss_body.contains(
      "<p class=\"ev-state\"><strong class=\"ev-state-word\">&quot; onclick=&quot;alert(1)&quot;&gt;&lt;script&gt;evil()&lt;/script&gt;</strong></p>",
    ),
  )
  assert_false(xss_body.contains("ev-state-note"))
  assert_false(xss_body.contains("<script>"))
  assert_false(xss_body.contains("onclick=\"alert(1)"))
}

///|
test "render_html deduplicates and lexicographically sorts 2000 reverse-sorted ADR refs" {
  let refs : Array[String] = []
  for i = 2000; i >= 1; i = i - 1 {
    refs.push(zero_pad_6(i))
  }
  // Include duplicate IDs with higher priority in frontmatter.
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(supersedes=["000500"], depends_on=[
      "001000", "000500",
    ]),
    adr_refs=refs,
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  assert_true(
    body.contains(
      "<section class=\"ev-section ev-section-related\"><h2 class=\"ev-section-title\" id=\"ev-related\">Related ADRs</h2>",
    ),
  )
  let ref_table = match
    extract_between(body, "<table class=\"ev-ref-table\">", "</table>") {
    Some(t) => t
    None => fail("missing ev-ref-table")
  }
  let tbody = match extract_between(ref_table, "<tbody>", "</tbody>") {
    Some(tb) => tb
    None => fail("missing tbody in ev-ref-table")
  }
  assert_eq(count_substr(tbody, "<tr "), 2000)

  // Priority ordering: Supersedes -> DependsOn -> Mentioned (Unicode scalar order within each)
  let sup_row = "<tr id=\"ev-ref-000500\"><th scope=\"row\">000500</th><td>supersedes</td></tr>"
  let dep_row = "<tr id=\"ev-ref-001000\"><th scope=\"row\">001000</th><td>depends-on</td></tr>"
  let sup_pos = find_substr(tbody, sup_row, 0)
  let dep_pos = find_substr(tbody, dep_row, 0)
  assert_true(sup_pos == 0)
  assert_true(dep_pos == sup_row.length())
  assert_eq(count_substr(tbody, "id=\"ev-ref-000500\""), 1)
  assert_eq(count_substr(tbody, "id=\"ev-ref-001000\""), 1)

  let mut cursor : Int32 = dep_pos + dep_row.length()
  for i = 1; i <= 2000; i = i + 1 {
    if i == 500 || i == 1000 {
      continue
    }
    let id = zero_pad_6(i)
    let needle = "<tr id=\"ev-ref-\{id}\"><th scope=\"row\">\{id}</th><td>mentioned</td></tr>"
    let found = find_substr(tbody, needle, cursor)
    assert_true(found == cursor)
    cursor = found + needle.length()
  }
  assert_eq(cursor, tbody.length())
}

///|
test "render_html preserves exact equality inside shared dummy span buckets" {
  let dummy : @ir.Span = { line: 0, col: 0, }
  let flow_a : @ir.FlowBlock = {
    title: "Flow Alpha",
    lanes: [],
    steps: [
      {
        id: "a",
        label: "Start A",
        lane: None,
        note: None,
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
    ],
    edges: [],
    span: dummy,
  }
  let flow_b : @ir.FlowBlock = {
    title: "Flow Beta",
    lanes: [],
    steps: [
      {
        id: "b",
        label: "Start B",
        lane: None,
        note: None,
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
    ],
    edges: [],
    span: dummy,
  }
  let tree_a : @ir.TreeBlock = {
    title: "Tree Alpha",
    children: [{ label: "Leaf A", note: None, children: [], }],
    span: dummy,
  }
  let tree_b : @ir.TreeBlock = {
    title: "Tree Beta",
    children: [{ label: "Leaf B", note: None, children: [], }],
    span: dummy,
  }
  let mb_a : @ir.MetricsBlock = {
    title: "Metrics Alpha",
    unit: None,
    breakdown: [],
    bars: [
      {
        label: "M1",
        value: @ir.MetricBarValue::Single(value_milli=1000L, raw="1"),
        note: None,
        tone: @ir.MetricTone::Ok,
      },
    ],
    threshold: None,
    span: dummy,
  }
  let mb_b : @ir.MetricsBlock = {
    title: "Metrics Beta",
    unit: None,
    breakdown: [],
    bars: [
      {
        label: "M2",
        value: @ir.MetricBarValue::Single(value_milli=2000L, raw="2"),
        note: None,
        tone: @ir.MetricTone::Accent,
      },
    ],
    threshold: None,
    span: dummy,
  }
  let cmp_listed : @ir.CompareBlock = {
    options: [{ key: "a", label: "Opt A", }, { key: "b", label: "Opt B", }],
    criteria: [
      {
        name: "Cost",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Low("low"),
        ],
      },
    ],
    verdict: "a",
    verdict_index: 0,
    span: dummy,
  }
  let cmp_unlisted : @ir.CompareBlock = {
    options: [{ key: "x", label: "Opt X", }, { key: "y", label: "Opt Y", }],
    criteria: [
      {
        name: "Speed",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Mid("mid"),
        ],
      },
    ],
    verdict: "x",
    verdict_index: 0,
    span: dummy,
  }
  let doc = minimal_doc(
    compares=[cmp_listed],
    flows=[flow_a, flow_b],
    trees=[tree_a, tree_b],
    metrics=[mb_a, mb_b],
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          @ir.Block::Flow(flow_a),
          @ir.Block::Flow(flow_b),
          @ir.Block::Tree(tree_a),
          @ir.Block::Tree(tree_b),
          @ir.Block::Compare(cmp_listed),
          @ir.Block::Compare(cmp_unlisted),
        ],
      },
      {
        kind: @ir.SectionKind::Evidence,
        heading: "Evidence",
        blocks: [@ir.Block::Metrics(mb_a), @ir.Block::Metrics(mb_b)],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  // Every distinct figure sharing dummy span renders in place exactly once.
  assert_eq(count_substr(body, "Flow Alpha"), 1)
  assert_eq(count_substr(body, "Flow Beta"), 1)
  assert_eq(count_substr(body, "Tree Alpha"), 1)
  assert_eq(count_substr(body, "Tree Beta"), 1)
  assert_eq(count_substr(body, "Metrics Alpha"), 1)
  assert_eq(count_substr(body, "Metrics Beta"), 1)

  // Only cmp_listed (matched by exact equality in doc.compares) gets id="ev-cmp-1";
  // cmp_unlisted with the identical dummy span renders without an id.
  assert_eq(count_substr(body, "<table class=\"ev-compare-table\">"), 2)
  assert_eq(
    count_substr(body, "<figure class=\"ev-compare-figure\" id=\"ev-cmp-1\">"),
    1,
  )
  assert_eq(count_substr(body, "<figure class=\"ev-compare-figure\">"), 1)
  assert_eq(count_substr(body, "id=\"ev-cmp-"), 1)
  assert_true(body.contains("Opt A"))
  assert_true(body.contains("Opt X"))
}

///|
test "render_html rejects doubled trailing delimiters in bold-lead list split" {
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        // All doubled delimiters -> must NOT convert to ev-lead-list or ev-lead-row.
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Foo。。")]),
            @ir.Inline::Text("First doubled period."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Bar::")]),
            @ir.Inline::Text("Second doubled colon."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Baz：.")]),
            @ir.Inline::Text("Mixed doubled delimiter."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Qux..")]),
            @ir.Inline::Text("ASCII doubled period."),
          ]),
        ]),
        // Mixed list: two valid single-delimiter leads + one doubled-delimiter item.
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Ok。")]),
            @ir.Inline::Text("Valid Japanese period."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Valid:")]),
            @ir.Inline::Text(" Valid ASCII colon."),
          ]),
          @ir.ListItem::simple([
            @ir.Inline::Strong([@ir.Inline::Text("Foo。。")]),
            @ir.Inline::Text("Must remain plain row."),
          ]),
        ]),
      ],
    },
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  // Only the second list qualifies as ev-lead-list; Foo。。 stays unsplit.
  assert_eq(count_substr(body, "<ul class=\"ev-list ev-lead-list\">"), 1)
  assert_eq(count_substr(body, "<div class=\"ev-lead-key\">"), 2)
  assert_false(
    body.contains("<div class=\"ev-lead-key\"><strong>Foo。。</strong></div>"),
  )
  assert_true(
    body.contains(
      "<li class=\"ev-lead-row ev-lead-row-plain\" id=\"ev-s1-b2-i3\"><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><strong>Foo。。</strong>Must remain plain row.</p></div></li>",
    ),
  )
}

///|
test "render_html detects lang=ja from Japanese H1 and recursive Block::Heading" {
  // Japanese H1 with English frontmatter title and English H2.
  let doc_h1 : @ir.DocumentIR = {
    ..minimal_doc(frontmatter=sample_frontmatter(title="English Title"), sections=[
      { kind: @ir.SectionKind::Context, heading: "Context", blocks: [], },
    ]),
    doc_title_h1: Some("日本語のタイトル"),
  }
  assert_true(
    @render.render_html(doc_h1, @ir.RenderOptions::default()).has_prefix(
      "<!DOCTYPE html><html lang=\"ja\"><head>",
    ),
  )

  // Japanese H3 subheading with English title, H1, and H2.
  let doc_h3 = minimal_doc(
    frontmatter=sample_frontmatter(title="English Title"),
    sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "Context",
        blocks: [
          @ir.Block::Heading(
            level=3,
            text=[@ir.Inline::Text("導入の背景")],
            raw_text="導入の背景",
          ),
        ],
      },
    ],
  )
  assert_true(
    @render.render_html(doc_h3, @ir.RenderOptions::default()).has_prefix(
      "<!DOCTYPE html><html lang=\"ja\"><head>",
    ),
  )

  // Katakana H4 nested inside a list item child block.
  let doc_nested_h4 = minimal_doc(
    frontmatter=sample_frontmatter(title="English Title"),
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          @ir.Block::BulletList([
            {
              inlines: [@ir.Inline::Text("Item")],
              children: [
                @ir.Block::Heading(
                  level=4,
                  text=[@ir.Inline::Text("アーキテクチャ")],
                  raw_text="アーキテクチャ",
                ),
              ],
            },
          ]),
        ],
      },
    ],
  )
  assert_true(
    @render.render_html(doc_nested_h4, @ir.RenderOptions::default()).has_prefix(
      "<!DOCTYPE html><html lang=\"ja\"><head>",
    ),
  )

  // English headings with Japanese body paragraph only stays "en".
  let doc_body_only = minimal_doc(
    frontmatter=sample_frontmatter(title="English Title"),
    sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "Context",
        blocks: [
          @ir.Block::Paragraph([@ir.Inline::Text("これは本文です。")]),
        ],
      },
    ],
  )
  assert_true(
    @render.render_html(doc_body_only, @ir.RenderOptions::default()).has_prefix(
      "<!DOCTYPE html><html lang=\"en\"><head>",
    ),
  )
}

///|
test "render_html emits unique ids and resolves every renderer-generated fragment href" {
  let cmp : @ir.CompareBlock = {
    options: [
      { key: "single", label: "Single static binary", },
      { key: "plugin", label: "External plugin", },
    ],
    criteria: [
      {
        name: "Latency",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Low("low"),
        ],
      },
      {
        name: "Bundle size",
        ratings: [
          @ir.CompareRating::Low("low"),
          @ir.CompareRating::High("high"),
        ],
      },
      {
        name: "Print fidelity",
        ratings: [@ir.CompareRating::Unknown, @ir.CompareRating::Mid("mid")],
      },
    ],
    verdict: "single",
    verdict_index: 0,
    span: { line: 40, col: 1, },
  }
  let flow : @ir.FlowBlock = {
    title: "Rollout Flow",
    lanes: [{ id: "ci", label: "CI Pipeline", }],
    steps: [
      {
        id: "s1",
        label: "Build",
        lane: Some("ci"),
        note: Some("Deterministic"),
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
      {
        id: "s2",
        label: "Verify",
        lane: Some("ci"),
        note: None,
        kind: @ir.FlowStepKind::Gate,
        zone: @ir.FlowZone::Gate,
      },
      {
        id: "s3",
        label: "Release",
        lane: Some("ci"),
        note: None,
        kind: @ir.FlowStepKind::End,
        zone: @ir.FlowZone::Irreversible,
      },
    ],
    edges: [
      { from: "s1", to: "s2", label: None, },
      { from: "s2", to: "s3", label: Some("pass"), },
    ],
    span: { line: 20, col: 1, },
  }
  let tree : @ir.TreeBlock = {
    title: "Package Layout",
    children: [
      {
        label: "Compiler",
        note: Some("Pure"),
        children: [{ label: "Render", note: None, children: [], }],
      },
      { label: "Hosts", note: None, children: [], },
    ],
    span: { line: 30, col: 1, },
  }
  let mb : @ir.MetricsBlock = {
    title: "Compile Budget",
    unit: Some("ms"),
    breakdown: [
      {
        label: "Parse",
        value_milli: 4000L,
        raw_value: "4",
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Render",
        value_milli: 6000L,
        raw_value: "6",
        tone: @ir.MetricTone::Accent,
      },
    ],
    bars: [
      {
        label: "Full build",
        value: @ir.MetricBarValue::Range(
          min_milli=8000L,
          max_milli=12000L,
          raw_min="8",
          raw_max="12",
        ),
        note: Some("Cold run"),
        tone: @ir.MetricTone::Ok,
      },
    ],
    threshold: Some({
      value_milli: 20000L,
      raw_value: "20",
      label: Some("Budget"),
    }),
    span: { line: 60, col: 1, },
  }

  let doc : @ir.DocumentIR = {
    ..minimal_doc(
      frontmatter=sample_frontmatter(
        title="Full Contract Coverage",
        status=@ir.AdrStatus::Accepted,
        depends_on=["000002", "000003"],
        supersedes=["000001"],
      ),
      sections=[
        {
          kind: @ir.SectionKind::Status,
          heading: "Status",
          blocks: [
            @ir.Block::Paragraph([
              @ir.Inline::Text("Accepted after architectural review."),
            ]),
          ],
        },
        {
          kind: @ir.SectionKind::Context,
          heading: "Context",
          blocks: [
            @ir.Block::Paragraph([
              @ir.Inline::Text("Builds on "),
              @ir.Inline::AdrRef("000002"),
              @ir.Inline::Text(" with deterministic output."),
            ]),
            @ir.Block::Flow(flow),
          ],
        },
        {
          kind: @ir.SectionKind::Decision,
          heading: "Decision",
          blocks: [
            @ir.Block::Paragraph([
              @ir.Inline::Text("Render one linear document with an index."),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("1. Document skeleton")],
              raw_text="1. Document skeleton",
            ),
            @ir.Block::Paragraph([
              @ir.Inline::Text("Single flow with stable anchors."),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("2. Diagram primitives")],
              raw_text="2. Diagram primitives",
            ),
            @ir.Block::Tree(tree),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Alternatives Considered")],
              raw_text="Alternatives Considered",
            ),
            @ir.Block::Paragraph([
              @ir.Inline::Text("Promoted alternatives subsection."),
            ]),
          ],
        },
        {
          kind: @ir.SectionKind::Alternatives,
          heading: "Alternatives",
          blocks: [
            @ir.Block::BulletList([
              @ir.ListItem::simple([
                @ir.Inline::Strong([
                  @ir.Inline::Text("Single static binary (adopted)"),
                ]),
                @ir.Inline::Text(": Minimal deployment surface."),
              ]),
              @ir.ListItem::simple([
                @ir.Inline::Strong([
                  @ir.Inline::Text("External plugin (rejected)"),
                ]),
                @ir.Inline::Text(": Extra runtime boundary."),
              ]),
            ]),
            @ir.Block::Compare(cmp),
          ],
        },
        {
          kind: @ir.SectionKind::Consequences,
          heading: "Consequences",
          blocks: [
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Pros")],
              raw_text="Pros",
            ),
            @ir.Block::BulletList([
              @ir.ListItem::simple([@ir.Inline::Text("Simpler reading order.")]),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Cons / Tradeoffs")],
              raw_text="Cons / Tradeoffs",
            ),
            @ir.Block::BulletList([
              @ir.ListItem::simple([@ir.Inline::Text("Longer vertical scroll.")]),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Risks")],
              raw_text="Risks",
            ),
            @ir.Block::BulletList([
              @ir.ListItem::simple([
                @ir.Inline::Text("Wide tables need horizontal scroll."),
              ]),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Unknowns")],
              raw_text="Unknowns",
            ),
            @ir.Block::BulletList([
              @ir.ListItem::simple([@ir.Inline::Text("Unknown item one")]),
              @ir.ListItem::simple([@ir.Inline::Text("Unknown item two")]),
              @ir.ListItem::simple([@ir.Inline::Text("Unknown item three")]),
              @ir.ListItem::simple([@ir.Inline::Text("Unknown item four")]),
            ]),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Revisit Threshold")],
              raw_text="Revisit Threshold",
            ),
            @ir.Block::Paragraph([
              @ir.Inline::Text("Revisit when document size exceeds 100KB."),
            ]),
          ],
        },
        {
          kind: @ir.SectionKind::Evidence,
          heading: "Evidence",
          blocks: [
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Benchmarks")],
              raw_text="Benchmarks",
            ),
            @ir.Block::Metrics(mb),
            @ir.Block::Heading(
              level=3,
              text=[@ir.Inline::Text("Notes")],
              raw_text="Notes",
            ),
            @ir.Block::CodeBlock(lang="text", code="sample output"),
            @ir.Block::Table(
              headers=[[@ir.Inline::Text("Check")], [@ir.Inline::Text("Pass")]],
              rows=[
                [[@ir.Inline::Text("Determinism")], [@ir.Inline::Text("Yes")]],
              ],
            ),
          ],
        },
        {
          kind: @ir.SectionKind::Other("Migration Notes"),
          heading: "Migration Notes",
          blocks: [
            @ir.Block::Paragraph([
              @ir.Inline::Text("Switch callers in one commit."),
            ]),
          ],
        },
        {
          kind: @ir.SectionKind::Related,
          heading: "Related ADRs",
          blocks: [
            @ir.Block::BulletList([
              @ir.ListItem::simple([
                @ir.Inline::AdrRef("000001"),
                @ir.Inline::Text(": Superseded design."),
              ]),
              @ir.ListItem::simple([
                @ir.Inline::AdrRef("000002"),
                @ir.Inline::Text(": Core dependency."),
              ]),
              @ir.ListItem::simple([
                @ir.Inline::AdrRef("000004"),
                @ir.Inline::Text(": Mentioned reference."),
              ]),
            ]),
          ],
        },
      ],
      compares=[cmp],
      trees=[tree],
      flows=[flow],
      metrics=[mb],
      unknown_items=[
        "Unknown item one", "Unknown item two", "Unknown item three", "Unknown item four",
      ],
      revisit_thresholds=[
        @ir.Block::Paragraph([
          @ir.Inline::Text("Revisit when document size exceeds 100KB."),
        ]),
      ],
      pros=[
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Simpler reading order.")]),
        ]),
      ],
      cons_tradeoffs=[
        @ir.Block::BulletList([
          @ir.ListItem::simple([@ir.Inline::Text("Longer vertical scroll.")]),
        ]),
      ],
      risks=[
        @ir.Block::BulletList([
          @ir.ListItem::simple([
            @ir.Inline::Text("Wide tables need horizontal scroll."),
          ]),
        ]),
      ],
      adr_refs=["000001", "000002", "000003", "000004"],
      audit={
        weak_cells: [
          {
            compare_index: 0,
            criterion_index: 1,
            criterion_name: "Bundle size",
            verdict_rating: @ir.CompareRating::Low("low"),
            reason: "low_rating",
          },
          {
            compare_index: 0,
            criterion_index: 2,
            criterion_name: "Print fidelity",
            verdict_rating: @ir.CompareRating::Unknown,
            reason: "unknown_rating",
          },
        ],
        uncritical_verdicts: [],
        unknown_cell_count: 1,
        has_cons_tradeoffs: true,
      },
    ),
    doc_title_h1: Some("ADR-000013: Full Contract Coverage"),
  }

  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)

  // Collect every id="..." (checking uniqueness) and every href="#..." outside <style>.
  let id_set : Map[String, Bool] = Map([])
  let fragment_targets : Array[String] = []
  let len = html.length()
  let mut i : Int32 = 0
  while i < len {
    if html.code_unit_at(i).to_int() == 0x3c {
      let tag_end = find_substr(html, ">", i + 1)
      assert_true(tag_end > i)
      let tag = slice_units(html, i, tag_end + 1)
      if tag == "<style>" {
        let style_end = find_substr(html, "</style>", tag_end + 1)
        assert_true(style_end > tag_end)
        i = style_end + 8
        continue
      }
      if !tag.has_prefix("</") && tag != "<!DOCTYPE html>" {
        let mut pos : Int32 = 0
        while true {
          let id_attr = find_substr(tag, " id=\"", pos)
          if id_attr < 0 {
            break
          }
          let val_start = id_attr + 5
          let val_end = find_substr(tag, "\"", val_start)
          assert_true(val_end > val_start)
          let id_val = slice_units(tag, val_start, val_end)
          if id_set.contains(id_val) {
            fail("duplicate id attribute: " + id_val)
          }
          id_set[id_val] = true
          pos = val_end + 1
        }
        let mut h_pos : Int32 = 0
        while true {
          let href_attr = find_substr(tag, " href=\"#", h_pos)
          if href_attr < 0 {
            break
          }
          let val_start = href_attr + 8
          let val_end = find_substr(tag, "\"", val_start)
          assert_true(val_end > val_start)
          fragment_targets.push(slice_units(tag, val_start, val_end))
          h_pos = val_end + 1
        }
      }
      i = tag_end + 1
    } else {
      i += 1
    }
  }

  // Must actually exercise internal links across header, index, clauses, refs, and open items.
  assert_true(fragment_targets.length() >= 10)
  for target in fragment_targets {
    if !id_set.contains(target) {
      fail("dangling fragment href=\"#" + target + "\"")
    }
  }
}
