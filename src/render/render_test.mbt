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
    let name_start = i
    while i < len {
      let cu = tag.code_unit_at(i).to_int()
      if cu == 0x3d || cu == 0x20 || cu == 0x3e {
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
    } else if attr_name != "open" && attr_name != "checked" {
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
    audit,
  }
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
test "builtin_stylesheet is safe, non-empty, and implements light-only Forest and Mineral CSS" {
  let css = @render.builtin_stylesheet()
  assert_true(css.length() > 1000)
  assert_false(contains_ci(css, "</style"))
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "@import"))
  assert_false(contains_ci(css, "transition: all"))
  assert_true(css.contains("color-scheme: light;"))
  assert_false(contains_ci(css, "color-scheme: light dark"))
  assert_false(contains_ci(css, "prefers-color-scheme: dark"))
  assert_true(css.contains("#0d2621"))
  assert_true(css.contains("#13352e"))
  assert_true(css.contains("#1b463d"))
  assert_true(css.contains("rgba(230, 240, 236, 0.14)"))
  assert_true(css.contains("#eef2f0"))
  assert_true(css.contains("#f5f8f6"))
  assert_true(css.contains("#d4ded9"))
  assert_true(css.contains("#ffffff"))
  assert_true(css.contains("#111c19"))
  assert_true(css.contains("#42544f"))
  assert_true(css.contains("#f2f7f5"))
  assert_true(css.contains("#adc5bc"))
  assert_true(css.contains("#0f766e"))
  assert_true(css.contains("#0b5d57"))
  assert_true(css.contains("#eef8f5"))
  assert_true(css.contains("#5eead4"))
  assert_true(css.contains("#b45309"))
  assert_true(css.contains("#fef7e8"))
  assert_true(css.contains("#be123c"))
  assert_true(css.contains("#fdf2f4"))
  assert_true(css.contains("#5b6f68"))
  assert_false(css.contains("#166534"))
  assert_false(css.contains("#cfd8d5"))
  assert_false(css.contains("#f0fdfa"))
  assert_false(css.contains("#fffbeb"))
  assert_false(css.contains("#fff1f2"))
  assert_false(css.contains("#475854"))
  assert_true(css.contains("tabular-nums"))
  assert_true(css.contains(":has("))
  assert_true(css.contains("grid"))
  assert_true(css.contains("subgrid"))
  assert_true(css.contains("container-type: inline-size"))
  assert_true(css.contains("@container"))
  assert_true(css.contains("prefers-reduced-motion: reduce"))
  assert_true(css.contains("forced-colors: active"))
  assert_true(css.contains("@media print"))
  assert_true(css.contains("::details-content"))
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
  let compact_flow : @ir.FlowBlock = {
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
      @ir.Block::Tree(compact_tree),
      @ir.Block::Tree(large_tree),
      @ir.Block::Flow(compact_flow),
      @ir.Block::Metrics(mb),
    ],
  }
  let doc = minimal_doc(
    frontmatter=fm,
    sections=[sec],
    compares=[cmp],
    trees=[compact_tree, large_tree],
    flows=[compact_flow],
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
  assert_true(
    body.contains(
      "&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;&lt;img src=x onerror=alert(1)&gt;&quot; onclick=&quot;evil()",
    ),
  )
  assert_false(body.contains("<script>"))
  assert_false(body.contains("<img "))
  assert_false(body.contains("onclick=\"evil()"))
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
  let doc = minimal_doc(sections=[sec])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  assert_true(
    body.contains(
      "href=\"https://example.com/spec?a=1&amp;b=2\" rel=\"noopener noreferrer\">Docs</a>",
    ),
  )
  assert_true(
    body.contains(
      "href=\"http://example.org\" rel=\"noopener noreferrer\">HTTP</a>",
    ),
  )
  assert_true(
    body.contains(
      "href=\"mailto:dev@example.com\" rel=\"noopener noreferrer\">Email</a>",
    ),
  )
  assert_true(body.contains("href=\"#decision\">Jump nested</a>"))

  assert_true(body.contains("<span class=\"ev-blocked-link\">BadJS</span>"))
  assert_true(
    body.contains("<span class=\"ev-blocked-link\">BadMixedCase</span>"),
  )
  assert_true(body.contains("<span class=\"ev-blocked-link\">BadTab</span>"))
  assert_true(body.contains("<span class=\"ev-blocked-link\">BadData</span>"))
  assert_true(body.contains("<span class=\"ev-blocked-link\">BadVBS</span>"))
  // 4 safe links rendered in Lens 4 (Evidence & Context) and 4 in Lens 5 archive.
  assert_eq(count_substr(body, "<a "), 8)

  // A document with ONLY disallowed links must emit zero <a> tags.
  let blocked_only = minimal_doc(sections=[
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
  ])
  let blocked_html = @render.render_html(
    blocked_only,
    @ir.RenderOptions::default(),
  )
  assert_eq(count_substr(body_of(blocked_html), "<a "), 0)
  assert_true(
    body_of(blocked_html).contains(
      "<span class=\"ev-blocked-link\">Unsafe</span>",
    ),
  )
}

///|
test "render_html opens header directly with h1, shows telemetry, unknowns salience, and revisit threshold" {
  let doc_active = minimal_doc(
    frontmatter=sample_frontmatter(status=@ir.AdrStatus::Proposed),
    unknowns=[
      @ir.Block::BulletList([
        @ir.ListItem::simple([@ir.Inline::Text("Browser print behavior")]),
        @ir.ListItem::simple([@ir.Inline::Text("WASM binary size")]),
      ]),
    ],
    unknown_items=["Browser print behavior", "WASM binary size"],
    revisit_thresholds=[
      @ir.Block::Paragraph([@ir.Inline::Text("Revisit if bundle exceeds 200KB")]),
    ],
    audit={
      weak_cells: [],
      uncritical_verdicts: [],
      unknown_cell_count: 1,
      has_cons_tradeoffs: true,
    },
    sections=[
      {
        kind: @ir.SectionKind::Context,
        heading: "Context",
        blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Background")])],
      },
    ],
  )
  let html = @render.render_html(doc_active, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  // Header opens directly with <h1 class="ev-title"> (no eyebrow kicker above it).
  assert_true(
    body.contains(
      "<header class=\"ev-header\"><div class=\"ev-header-inner\"><h1 class=\"ev-title\">",
    ),
  )
  let h1_pos = find_substr(body, "<h1 class=\"ev-title\">", 0)
  let meta_pos = find_substr(body, "<div class=\"ev-meta-bar\">", 0)
  assert_true(h1_pos > 0 && meta_pos > h1_pos)
  assert_true(body.contains("ev-badge-status ev-status-proposed"))
  assert_true(
    body.contains(
      "<time class=\"ev-date\" datetime=\"2026-12-05\">2026-12-05</time>",
    ),
  )
  assert_true(
    body.contains("<span class=\"ev-chip ev-chip-ref\">[[000003]]</span>"),
  )
  assert_true(body.contains("[[000005]]"))
  assert_true(body.contains("[[000002]]"))
  assert_true(body.contains("Unknowns: <strong>3</strong>"))
  assert_true(body.contains("Refs: <strong>3</strong>"))
  assert_true(body.contains("Sections: <strong>1</strong>"))
  assert_true(
    body.contains("<section class=\"ev-tldr\" aria-label=\"Decision Summary\">"),
  )
  assert_true(body.contains("ev-unknowns-card ev-unknowns-active"))
  // 2 unknown_items + 1 unknown_cell_count = 3
  assert_true(body.contains("<span class=\"ev-count-badge\">3</span>"))
  assert_true(body.contains("Browser print behavior"))
  assert_true(body.contains("1 unknown rating cell (?)"))
  assert_true(body.contains("Revisit Threshold"))
  assert_true(body.contains("Revisit if bundle exceeds 200KB"))

  // Header and TL;DR must appear strictly before the first <details>
  let tldr_pos = find_substr(body, "<section class=\"ev-tldr\"", 0)
  let details_pos = find_substr(body, "<details ", 0)
  assert_true(tldr_pos > 0 && details_pos > tldr_pos)

  // Verify remaining lifecycle status badge classes and omitted 0-unknown TL;DR
  let statuses : Array[(@ir.AdrStatus, String)] = [
    (@ir.AdrStatus::Accepted, "ev-status-accepted"),
    (@ir.AdrStatus::Superseded, "ev-status-superseded"),
    (@ir.AdrStatus::Withdrawn, "ev-status-withdrawn"),
  ]
  for pair in statuses {
    let (st, cls) = pair
    let b = body_of(
      @render.render_html(
        minimal_doc(frontmatter=sample_frontmatter(status=st)),
        @ir.RenderOptions::default(),
      ),
    )
    assert_true(b.contains("ev-badge-status " + cls))
    assert_false(b.contains("ev-unknowns-clear"))
    assert_false(b.contains("No explicit unknowns recorded."))
    assert_false(b.contains("ev-tldr-grid"))
    assert_false(b.contains("Revisit Threshold"))
  }
}

///|
test "render_html wires pure-CSS 5-lens radio console and omits empty optional lenses" {
  // Minimal doc: only Lens 1 (Overview & Flow) and Lens 5 (Graph & Full Text) are active.
  let sparse = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
  )
  let sparse_html = @render.render_html(sparse, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(sparse_html)
  let sparse_body = body_of(sparse_html)
  assert_true(
    sparse_body.contains(
      "id=\"ev-lens-1\" name=\"ev-lens\" class=\"ev-lens-input\" checked",
    ),
  )
  assert_false(sparse_body.contains("id=\"ev-lens-2\""))
  assert_false(sparse_body.contains("id=\"ev-lens-3\""))
  assert_false(sparse_body.contains("id=\"ev-lens-4\""))
  assert_true(
    sparse_body.contains(
      "id=\"ev-lens-5\" name=\"ev-lens\" class=\"ev-lens-input\">",
    ),
  )
  assert_eq(count_substr(sparse_body, "class=\"ev-lens-tab\""), 2)
  assert_false(sparse_body.contains("ev-console-expanded"))

  // Full doc: all 5 lenses active, sibling radio ordering guaranteed before bar and panels.
  let full = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Status,
      heading: "Status",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Accepted.")])],
    },
    {
      kind: @ir.SectionKind::Context,
      heading: "Context",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Context body.")])],
    },
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Decision body.")])],
    },
    {
      kind: @ir.SectionKind::Alternatives,
      heading: "Alternatives",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Option B rejected.")])],
    },
    {
      kind: @ir.SectionKind::Consequences,
      heading: "Consequences",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Conseq body.")])],
    },
    {
      kind: @ir.SectionKind::Evidence,
      heading: "Evidence",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Bench result.")])],
    },
    {
      kind: @ir.SectionKind::Related,
      heading: "Related ADRs",
      blocks: [@ir.Block::Paragraph([@ir.Inline::AdrRef("000003")])],
    },
  ])
  let full_html = @render.render_html(full, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(full_html)
  let full_body = body_of(full_html)
  assert_eq(count_substr(full_body, "class=\"ev-lens-tab\""), 5)
  assert_true(full_body.contains("id=\"ev-lens-1\""))
  assert_true(full_body.contains("id=\"ev-lens-2\""))
  assert_true(full_body.contains("id=\"ev-lens-3\""))
  assert_true(full_body.contains("id=\"ev-lens-4\""))
  assert_true(full_body.contains("id=\"ev-lens-5\""))

  let r5_pos = find_substr(full_body, "id=\"ev-lens-5\"", 0)
  let bar_pos = find_substr(full_body, "<div class=\"ev-lens-bar-wrap\">", 0)
  let panels_pos = find_substr(
    full_body, "<main class=\"ev-main ev-lens-panels\">", 0,
  )
  assert_true(r5_pos > 0 && bar_pos > r5_pos && panels_pos > bar_pos)
  assert_true(full_body.contains("Overview &amp; Flow"))
  assert_true(full_body.contains("Alternatives"))
  assert_true(full_body.contains("Tradeoffs &amp; Unknowns"))
  assert_true(full_body.contains("Evidence &amp; Context"))
  assert_true(full_body.contains("Graph &amp; Full Text"))

  // expand_all adds ev-console-expanded class.
  let exp_body = body_of(@render.render_html(full, { expand_all: true, }))
  assert_true(
    exp_body.contains("<div class=\"ev-console ev-console-expanded\">"),
  )
}

///|
test "render_html renders 4-quadrant tradeoffs and pure-CSS unknowns spotlight toggle" {
  let doc = minimal_doc(
    sections=[
      {
        kind: @ir.SectionKind::Consequences,
        heading: "Consequences",
        blocks: [
          @ir.Block::Paragraph([@ir.Inline::Text("Full consequences prose.")]),
        ],
      },
    ],
    pros=[@ir.Block::Paragraph([@ir.Inline::Text("Zero JS footprint.")])],
    cons_tradeoffs=[
      @ir.Block::Paragraph([@ir.Inline::Text("Static CSS tabs only.")]),
    ],
    risks=[@ir.Block::Paragraph([@ir.Inline::Text("Wide tables scroll.")])],
    unknown_items=["Mobile Safari print margin"],
    revisit_thresholds=[
      @ir.Block::Paragraph([@ir.Inline::Text("Revisit if CSS > 64KB.")]),
    ],
    audit={
      weak_cells: [],
      uncritical_verdicts: [],
      unknown_cell_count: 1,
      has_cons_tradeoffs: true,
    },
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  let chk_pos = find_substr(
    body, "<input type=\"checkbox\" id=\"ev-spotlight-unknowns\" class=\"ev-spotlight-input\">",
    0,
  )
  let lbl_pos = find_substr(
    body, "<label for=\"ev-spotlight-unknowns\" class=\"ev-spotlight-toggle\">",
    0,
  )
  let grid_pos = find_substr(body, "<div class=\"ev-quad-grid\">", 0)
  assert_true(chk_pos > 0 && lbl_pos > chk_pos && grid_pos > lbl_pos)
  assert_true(body.contains("Spotlight unknowns &amp; gates"))
  assert_true(body.contains("ev-quad ev-quad-gains ev-quad-dim"))
  assert_true(body.contains("ev-quad ev-quad-losses ev-quad-dim"))
  assert_true(body.contains("ev-quad ev-quad-risks ev-quad-focus"))
  assert_true(body.contains("ev-quad ev-quad-unknowns ev-quad-focus"))
  assert_true(body.contains("Zero JS footprint."))
  assert_true(body.contains("Static CSS tabs only."))
  assert_true(body.contains("Wide tables scroll."))
  assert_true(body.contains("Mobile Safari print margin"))
  assert_true(body.contains("Revisit if CSS &gt; 64KB."))
  assert_true(body.contains("<details class=\"ev-conseq-full\">"))
  assert_false(body.contains("<details class=\"ev-conseq-full\" open>"))

  let exp_body = body_of(@render.render_html(doc, { expand_all: true, }))
  assert_true(exp_body.contains("<details class=\"ev-conseq-full\" open>"))

  // Without structured slots, Consequences renders inline with no spotlight toggle.
  let plain_conseq = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Consequences,
      heading: "Consequences",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Plain prose only.")])],
    },
  ])
  let plain_body = body_of(
    @render.render_html(plain_conseq, @ir.RenderOptions::default()),
  )
  assert_false(plain_body.contains("ev-spotlight-unknowns"))
  assert_false(plain_body.contains("ev-quad-grid"))
  assert_true(plain_body.contains("Plain prose only."))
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

  // Only the qualifying list in Lens 1 gets ev-lead-list (Source Archive stays verbatim).
  assert_eq(count_substr(body, "<ul class=\"ev-list ev-lead-list\">"), 1)
  assert_eq(count_substr(body, "<div class=\"ev-lead-key\">"), 2)
  assert_true(body.contains("ev-lead-row ev-lead-row-plain"))
  assert_true(
    body.contains(
      "<div class=\"ev-lead-val\"><div class=\"ev-table-scroll\"><table class=\"ev-md-table\">",
    ),
  )
  // Both Lens 1 and Lens 5 archive wrap the nested table in ev-table-scroll.
  assert_eq(
    count_substr(
      body, "<div class=\"ev-table-scroll\"><table class=\"ev-md-table\">",
    ),
    2,
  )
}

///|
test "render_html renders ev-flow compact swimlane SVG and HTML fallback with XSS safety" {
  let flow : @ir.FlowBlock = {
    title: "Staged Migration",
    lanes: [
      { id: "go", label: "Go Binary", },
      { id: "py", label: "Python Guard", },
    ],
    steps: [
      {
        id: "s1",
        label: "Compare",
        lane: Some("py"),
        note: Some("0 mismatches"),
        kind: @ir.FlowStepKind::Start,
        zone: @ir.FlowZone::Reversible,
      },
      {
        id: "g1",
        label: "Gate a-d",
        lane: None,
        note: Some("All checks"),
        kind: @ir.FlowStepKind::Gate,
        zone: @ir.FlowZone::Gate,
      },
      {
        id: "s2",
        label: "Retire Py",
        lane: Some("go"),
        note: None,
        kind: @ir.FlowStepKind::End,
        zone: @ir.FlowZone::Irreversible,
      },
    ],
    edges: [
      { from: "s1", to: "g1", label: Some("verify"), },
      { from: "g1", to: "s2", label: None, },
      { from: "s2", to: "s1", label: Some("rollback"), },
    ],
    span: { line: 10, col: 1, },
  }
  let doc = minimal_doc(flows=[flow], sections=[
    {
      kind: @ir.SectionKind::Context,
      heading: "Context",
      blocks: [@ir.Block::Flow(flow)],
    },
  ])
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  // Surfaced in Lens 1 spotlight + Lens 4 Context + Lens 5 archive = 3 SVGs, all with unique IDs.
  assert_eq(count_substr(body, "<svg class=\"ev-flow-svg\""), 3)
  assert_true(body.contains("ev-flow-zone-reversible"))
  assert_true(body.contains("ev-flow-zone-gate"))
  assert_true(body.contains("ev-flow-zone-irreversible"))
  assert_true(body.contains("ev-flow-lane-bg"))
  assert_true(body.contains("ev-flow-lane-label"))
  assert_true(body.contains("ev-flow-box-gate"))
  assert_true(body.contains("ev-flow-gate-cap"))
  assert_true(body.contains("<polygon class=\"ev-flow-arrow\""))
  assert_true(body.contains("verify"))
  assert_true(body.contains("rollback"))
  assert_true(body.contains("Flows: <strong>1</strong>"))

  // Large flow (13 steps > compact max_steps 12) falls back to accessible HTML <ol>.
  let many_steps : Array[@ir.FlowStep] = []
  let many_edges : Array[@ir.FlowEdge] = []
  for i = 1; i <= 13; i = i + 1 {
    let sid = "s" + i.to_string()
    many_steps.push({
      id: sid,
      label: "Step <" + i.to_string() + ">",
      lane: Some("main"),
      note: if i == 1 {
        Some("First & initial")
      } else {
        None
      },
      kind: if i == 1 {
        @ir.FlowStepKind::Start
      } else {
        @ir.FlowStepKind::Step
      },
      zone: if i <= 12 {
        @ir.FlowZone::Reversible
      } else {
        @ir.FlowZone::Irreversible
      },
    })
    if i > 1 {
      many_edges.push({
        from: "s" + (i - 1).to_string(),
        to: sid,
        label: Some("go<" + i.to_string() + ">"),
      })
    }
  }
  let big_flow : @ir.FlowBlock = {
    title: "Oversized <Flow>",
    lanes: [{ id: "main", label: "Main <Lane>", }],
    steps: many_steps,
    edges: many_edges,
    span: { line: 50, col: 1, },
  }
  let big_html = @render.render_html(
    minimal_doc(flows=[big_flow]),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(big_html)
  let big_body = body_of(big_html)
  assert_false(big_body.contains("<svg class=\"ev-flow-svg\""))
  assert_true(big_body.contains("<ol class=\"ev-flow-fallback\">"))
  assert_true(big_body.contains("Oversized &lt;Flow&gt;"))
  assert_true(big_body.contains("Step &lt;13&gt;"))
  assert_true(big_body.contains("Main &lt;Lane&gt;"))
  assert_true(big_body.contains("First &amp; initial"))
  assert_true(big_body.contains("go&lt;2&gt;"))
}

///|
test "render_html renders ev-metrics stacked breakdown, range bars, and clamped vs unclamped threshold" {
  let clamped_mb : @ir.MetricsBlock = {
    title: "Hook Latency",
    unit: Some("ms"),
    breakdown: [
      {
        label: "Both deny",
        value_milli: 977000L,
        raw_value: "977",
        tone: @ir.MetricTone::Accent,
      },
      {
        label: "Both allow",
        value_milli: 820000L,
        raw_value: "820",
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Exceptions",
        value_milli: 2000L,
        raw_value: "2",
        tone: @ir.MetricTone::Warn,
      },
    ],
    bars: [
      {
        label: "Go direct",
        value: @ir.MetricBarValue::Range(
          min_milli=7000L,
          max_milli=18000L,
          raw_min="7",
          raw_max="18",
        ),
        note: Some("10 runs"),
        tone: @ir.MetricTone::Ok,
      },
      {
        label: "Python pyenv",
        value: @ir.MetricBarValue::Range(
          min_milli=119000L,
          max_milli=456000L,
          raw_min="119",
          raw_max="456",
        ),
        note: None,
        tone: @ir.MetricTone::Danger,
      },
    ],
    threshold: Some({
      value_milli: 10000000L,
      raw_value: "10000",
      label: Some("Timeout"),
    }),
    span: { line: 20, col: 1, },
  }
  let html = @render.render_html(
    minimal_doc(metrics=[clamped_mb], sections=[
      {
        kind: @ir.SectionKind::Evidence,
        heading: "Evidence",
        blocks: [@ir.Block::Metrics(clamped_mb)],
      },
    ]),
    @ir.RenderOptions::default(),
  )
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  assert_true(body.contains("Metrics: <strong>1</strong>"))
  assert_true(body.contains("ev-metrics-breakdown-svg"))
  assert_true(body.contains("ev-metric-seg-accent"))
  assert_true(body.contains("ev-metric-seg-ok"))
  assert_true(body.contains("ev-metric-seg-warn"))
  assert_true(body.contains("ev-metric-seg-danger"))
  assert_true(body.contains("54.3%"))
  assert_true(body.contains("45.6%"))
  assert_true(body.contains("0.1%"))
  assert_true(body.contains("ev-metrics-bars-svg"))
  assert_true(body.contains("ev-metric-bar-range"))
  assert_true(body.contains("7\u{2013}18 ms"))
  assert_true(body.contains("119\u{2013}456 ms"))
  assert_true(body.contains("10 runs"))
  assert_true(body.contains("ev-metric-threshold-clamped"))
  assert_true(body.contains("ev-metric-break"))
  assert_true(body.contains("limit -&gt; Timeout (10000 ms)"))

  // Unclamped threshold (within 2x of max bar) omits break indicator and "limit ->".
  let unclamped_mb : @ir.MetricsBlock = {
    title: "Build Time",
    unit: Some("s"),
    breakdown: [],
    bars: [
      {
        label: "Cold build",
        value: @ir.MetricBarValue::Single(value_milli=5360L, raw="5.36"),
        note: None,
        tone: @ir.MetricTone::Neutral,
      },
    ],
    threshold: Some({
      value_milli: 10000L,
      raw_value: "10",
      label: Some("Budget"),
    }),
    span: { line: 40, col: 1, },
  }
  let unclamped_body = body_of(
    @render.render_html(
      minimal_doc(metrics=[unclamped_mb]),
      @ir.RenderOptions::default(),
    ),
  )
  assert_true(unclamped_body.contains("ev-metric-threshold"))
  assert_false(unclamped_body.contains("ev-metric-threshold-clamped"))
  assert_false(unclamped_body.contains("limit -&gt;"))
  assert_true(unclamped_body.contains("Budget (10 s)"))
  assert_true(unclamped_body.contains("5.36 s"))
}

///|
test "render_html generates ADR dependency graph SVG with priority dedup, lex sort, two-col, and >24 fallback" {
  // Duplicate ID "000002" in all 3 lists -> supersedes wins.
  // Duplicate ID "000010" in depends_on and adr_refs -> depends-on wins.
  // Lex order (NOT shortlex!): "000010" < "0002" because '0' < '2' at index 3.
  let doc = minimal_doc(
    frontmatter=sample_frontmatter(supersedes=["000002"], depends_on=[
      "0002", "000002", "000010",
    ]),
    adr_refs=["000010", "000002", "000005"],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)

  assert_true(body.contains("<svg class=\"ev-dep-svg\" role=\"img\""))
  assert_true(body.contains("Refs: <strong>4</strong>"))
  assert_true(
    body.contains(
      "4 related ADR references (1 supersedes, 2 depends-on, 1 body references)",
    ),
  )
  let svg = match extract_between(body, "<svg class=\"ev-dep-svg\"", "</svg>") {
    Some(s) => s
    None => fail("missing dep graph svg")
  }
  let pos_000002 = find_substr(svg, "[[000002]]", 0)
  let pos_000005 = find_substr(svg, "[[000005]]", 0)
  let pos_000010 = find_substr(svg, "[[000010]]", 0)
  let pos_0002 = find_substr(svg, "[[0002]]", 0)
  assert_true(
    pos_000002 > 0 &&
    pos_000005 > pos_000002 &&
    pos_000010 > pos_000005 &&
    pos_0002 > pos_000010,
  )
  assert_eq(count_substr(svg, "[[000002]]"), 1)
  assert_eq(count_substr(svg, "[[000010]]"), 1)
  assert_true(svg.contains("Current ADR"))
  assert_true(svg.contains("<polygon class=\"ev-dep-arrow "))

  // 14 unique refs (> 12, <= 24): compact balanced two-column SVG with both left & right arrows.
  let refs_14 : Array[String] = []
  for i = 1; i <= 14; i = i + 1 {
    let s = if i < 10 {
      "00000" + i.to_string()
    } else {
      "0000" + i.to_string()
    }
    refs_14.push(s)
  }
  let doc_14 = minimal_doc(
    frontmatter=sample_frontmatter(depends_on=[], supersedes=[]),
    adr_refs=refs_14,
  )
  let html_14 = @render.render_html(doc_14, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_14)
  let body_14 = body_of(html_14)
  assert_true(body_14.contains("<svg class=\"ev-dep-svg\""))
  assert_eq(count_substr(body_14, "<polygon class=\"ev-dep-arrow "), 14)
  let dep_inputs_14 : Array[@layout.DepNodeInput] = []
  for id in refs_14 {
    dep_inputs_14.push({ id, role: "ref", })
  }
  let laid_14 = @layout.layout_dep_graph(
    dep_inputs_14, "Current ADR", "proposed",
  )
  let mut cur_left_14 : Int32 = 0
  let mut cur_right_14 : Int32 = 0
  for n in laid_14.nodes {
    if n.is_current {
      cur_left_14 = n.x
      cur_right_14 = n.x + n.width
      break
    }
  }
  // Left-column arrow points right (base at cur_left - 8); right-column points left (base at cur_right + 8).
  assert_true(body_14.contains("points=\"\{cur_left_14},"))
  assert_true(body_14.contains(" \{cur_left_14 - 8},"))
  assert_true(body_14.contains("points=\"\{cur_right_14},"))
  assert_true(body_14.contains(" \{cur_right_14 + 8},"))

  // 25 unique refs (> 24): falls back to grouped HTML ledger.
  let refs_25 : Array[String] = []
  for i = 1; i <= 25; i = i + 1 {
    let s = if i < 10 {
      "00000" + i.to_string()
    } else {
      "0000" + i.to_string()
    }
    refs_25.push(s)
  }
  let doc_25 = minimal_doc(
    frontmatter=sample_frontmatter(supersedes=["000001"], depends_on=["000002"]),
    adr_refs=refs_25,
  )
  let html_25 = @render.render_html(doc_25, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_25)
  let body_25 = body_of(html_25)
  assert_false(body_25.contains("<svg class=\"ev-dep-svg\""))
  assert_true(body_25.contains("<div class=\"ev-dep-fallback\">"))
  assert_true(body_25.contains("Supersedes (1)"))
  assert_true(body_25.contains("Depends on (1)"))
  assert_true(body_25.contains("Referenced in body (23)"))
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
  // pre-attentive budget MUST suppress ev-audit-notice for compare 0!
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
          reason: "verdict is low",
        },
        {
          compare_index: 0,
          criterion_index: 2,
          criterion_name: "将来互換",
          verdict_rating: @ir.CompareRating::Unknown,
          reason: "verdict is unknown",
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
  assert_true(
    body_weak.contains(
      "2 weak or unknown verdict criteria flagged in Alternatives.",
    ),
  )

  // Compare matrix in Lens 2 appears strictly before Lens 5 <details>
  let table_pos = find_substr(
    body_weak, "<table class=\"ev-compare-table\">", 0,
  )
  let details_pos = find_substr(body_weak, "<details ", 0)
  assert_true(table_pos > 0 && details_pos > table_pos)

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
  let doc_mixed = minimal_doc(compares=[cmp_jp, cmp_en], audit={
    weak_cells: [
      {
        compare_index: 0,
        criterion_index: 1,
        criterion_name: "実装コスト",
        verdict_rating: @ir.CompareRating::Low("低"),
        reason: "verdict is low",
      },
    ],
    uncritical_verdicts: [
      { compare_index: 1, verdict_key: "a", verdict_label: "Pure WASM", },
    ],
    unknown_cell_count: 1,
    has_cons_tradeoffs: false,
  })
  let body_mixed = body_of(
    @render.render_html(doc_mixed, @ir.RenderOptions::default()),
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
    body_flat.contains("<figure class=\"ev-tree-figure ev-tree-flat\">"),
  )
  assert_true(
    body_flat.contains(
      "<figcaption class=\"ev-tree-caption\">Pipeline Stages</figcaption>",
    ),
  )
  assert_true(body_flat.contains("<ul class=\"ev-flat-list\">"))
  assert_true(body_flat.contains("Layer 1"))
  assert_false(body_flat.contains("<svg class=\"ev-tree-svg\""))
  assert_false(body_flat.contains("ev-tree-ortho"))

  // 2. Compact inline SVG branch (2 trees rendered in Lens 1 and Lens 5 archive with 4 unique IDs)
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
  assert_eq(count_substr(body_compact, "<svg class=\"ev-tree-svg\""), 4)
  assert_true(body_compact.contains("role=\"img\""))
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-1 ev-tree-desc-1\""),
  )
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-2 ev-tree-desc-2\""),
  )
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-3 ev-tree-desc-3\""),
  )
  assert_true(
    body_compact.contains("aria-labelledby=\"ev-tree-title-4 ev-tree-desc-4\""),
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
  let doc = minimal_doc(sections=[
    {
      kind: @ir.SectionKind::Status,
      heading: "Status",
      blocks: [@ir.Block::Paragraph([@ir.Inline::Text("Proposed")])],
    },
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
          text=[@ir.Inline::Text("Subheading")],
          raw_text="Subheading",
        ),
      ],
    },
    {
      kind: @ir.SectionKind::Consequences,
      heading: "Consequences",
      blocks: [],
    },
  ])
  let html_default = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html_default)
  let body_default = body_of(html_default)
  assert_eq(count_substr(body_default, "<details class=\"ev-section\">"), 3)
  assert_eq(
    count_substr(body_default, "<details class=\"ev-section\" open>"),
    0,
  )
  assert_true(body_default.contains("(1 block)"))
  assert_true(body_default.contains("(3 blocks)"))
  assert_true(body_default.contains("(0 blocks)"))
  assert_true(
    body_default.contains(
      "<ol class=\"ev-list ev-list-ordered\"><li>Step 1<ul class=\"ev-list\"><li>Detail A</li></ul></li></ol>",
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
  assert_eq(
    count_substr(body_expanded, "<details class=\"ev-section\" open>"),
    3,
  )
  assert_eq(count_substr(body_expanded, "<details class=\"ev-section\">"), 0)
  assert_true(body_expanded.contains("ev-console-expanded"))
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
        @ir.Block::Tree(tree),
      ],
    },
  ])
  let first = @render.render_html(doc, @ir.RenderOptions::default())
  let second = @render.render_html(doc, @ir.RenderOptions::default())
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
  let deep_body = body_of(
    @render.render_html(
      minimal_doc(trees=[deep_tree]),
      @ir.RenderOptions::default(),
    ),
  )
  assert_true(deep_body.contains("<ul class=\"ev-tree-ortho\">"))
  assert_false(deep_body.contains("<svg class=\"ev-tree-svg\""))

  // Unknown-cell-only salience (no explicit narrative unknowns, 2 `?` cells)
  let cell_unknown_body = body_of(
    @render.render_html(
      minimal_doc(audit={
        weak_cells: [],
        uncritical_verdicts: [],
        unknown_cell_count: 2,
        has_cons_tradeoffs: true,
      }),
      @ir.RenderOptions::default(),
    ),
  )
  assert_true(cell_unknown_body.contains("ev-unknowns-active"))
  assert_true(
    cell_unknown_body.contains("<span class=\"ev-count-badge\">2</span>"),
  )
  assert_true(
    cell_unknown_body.contains(
      "2 unknown rating cells (?) in decision matrices.",
    ),
  )

  // Heading level clamping, empty inline heading fallback, code block without lang,
  // pipe table, and Other section fallback in Lens 1 when Decision is absent.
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
      "<h3 class=\"ev-lens-section-heading\" id=\"ev-s1\">Appendix</h3>",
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
test "render_html renders AdrStatus::Custom with fixed ev-status-custom class and XSS escaping" {
  assert_true(@render.builtin_stylesheet().contains(".ev-status-custom"))

  let draft_doc = minimal_doc(
    frontmatter=sample_frontmatter(status=@ir.AdrStatus::Custom("draft")),
  )
  let draft_html = @render.render_html(draft_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(draft_html)
  assert_true(
    body_of(draft_html).contains(
      "<span class=\"ev-badge-status ev-status-custom\">draft</span>",
    ),
  )

  let xss_status = "\" onclick=\"alert(1)\"><script>evil()</script>"
  let xss_doc = minimal_doc(
    frontmatter=sample_frontmatter(status=@ir.AdrStatus::Custom(xss_status)),
  )
  let xss_html = @render.render_html(xss_doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(xss_html)
  let xss_body = body_of(xss_html)
  assert_true(
    xss_body.contains(
      "<span class=\"ev-badge-status ev-status-custom\">&quot; onclick=&quot;alert(1)&quot;&gt;&lt;script&gt;evil()&lt;/script&gt;</span>",
    ),
  )
  assert_false(xss_body.contains("<script>"))
  assert_false(xss_body.contains("onclick=\"alert(1)"))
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
  assert_true(body.contains("Refs: <strong>2000</strong>"))
  assert_true(body.contains("Supersedes (1)"))
  assert_true(body.contains("Depends on (1)"))
  assert_true(body.contains("Referenced in body (1998)"))

  let ref_group = match
    extract_between(body, "Referenced in body (1998)</h4>", "</div>") {
    Some(g) => g
    None => fail("missing body ref fallback group")
  }
  assert_false(ref_group.contains("[[000500]]"))
  assert_false(ref_group.contains("[[001000]]"))
  let mut cursor : Int32 = 0
  for i = 1; i <= 2000; i = i + 1 {
    if i == 500 || i == 1000 {
      continue
    }
    let needle = "[[" + zero_pad_6(i) + "]]"
    let found = find_substr(ref_group, needle, cursor)
    assert_true(found >= cursor)
    cursor = found + needle.length()
  }
}

///|
test "render_html preserves exact equality inside shared dummy span buckets" {
  let dummy : @ir.Span = { line: 0, col: 0, }
  let flow_inline : @ir.FlowBlock = {
    title: "Inline Flow",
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
  let flow_extra : @ir.FlowBlock = {
    title: "Spotlight Flow",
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
  let tree_inline : @ir.TreeBlock = {
    title: "Inline Tree",
    children: [{ label: "Leaf A", note: None, children: [], }],
    span: dummy,
  }
  let tree_extra : @ir.TreeBlock = {
    title: "Spotlight Tree",
    children: [{ label: "Leaf B", note: None, children: [], }],
    span: dummy,
  }
  let mb_inline : @ir.MetricsBlock = {
    title: "Inline Metrics",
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
  let mb_extra : @ir.MetricsBlock = {
    title: "Spotlight Metrics",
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
  let cmp_hoisted : @ir.CompareBlock = {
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
  let cmp_unhoisted : @ir.CompareBlock = {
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
    compares=[cmp_hoisted],
    flows=[flow_inline, flow_extra],
    trees=[tree_inline, tree_extra],
    metrics=[mb_inline, mb_extra],
    sections=[
      {
        kind: @ir.SectionKind::Decision,
        heading: "Decision",
        blocks: [
          @ir.Block::Flow(flow_inline),
          @ir.Block::Tree(tree_inline),
          @ir.Block::Compare(cmp_hoisted),
          @ir.Block::Compare(cmp_unhoisted),
        ],
      },
      {
        kind: @ir.SectionKind::Evidence,
        heading: "Evidence",
        blocks: [@ir.Block::Metrics(mb_inline)],
      },
    ],
  )
  let html = @render.render_html(doc, @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  let spotlight_diagrams = match
    extract_between(
      body, "<div class=\"ev-spotlight-diagrams\"", "</div><article",
    ) {
    Some(s) => s
    None => fail("missing Lens 1 spotlight diagrams container")
  }
  assert_true(spotlight_diagrams.contains("Spotlight Flow"))
  assert_false(spotlight_diagrams.contains("Inline Flow"))
  assert_true(spotlight_diagrams.contains("Spotlight Tree"))
  assert_false(spotlight_diagrams.contains("Inline Tree"))

  let spotlight_metrics = match
    extract_between(
      body, "<div class=\"ev-metrics-spotlight\">", "</div><article",
    ) {
    Some(s) => s
    None => fail("missing Lens 4 spotlight metrics container")
  }
  assert_true(spotlight_metrics.contains("Spotlight Metrics"))
  assert_false(spotlight_metrics.contains("Inline Metrics"))

  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-2\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }
  assert_eq(count_substr(panel1, "class=\"ev-compare-ref\""), 1)
  assert_true(panel1.contains("Opt X"))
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
      "<li class=\"ev-lead-row ev-lead-row-plain\" id=\"ev-s1-b2-i3\"><div class=\"ev-lead-val\"><strong>Foo。。</strong>Must remain plain row.</div></li>",
    ),
  )
}

///|
test "builtin_stylesheet enforces white-ground surfaces, light print mode, and flow edge label halos" {
  let css = @render.builtin_stylesheet()
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "transition: all"))
  assert_false(contains_ci(css, "prefers-color-scheme"))

  // TL;DR cards and status strip stay crisp white with colored left structural rules.
  for
    sel in [
      ".ev-unknowns-active {", ".ev-unknowns-clear {", ".ev-verdict-card {", ".ev-revisit-card {",
      ".ev-status-strip {",
    ] {
    let rule = match extract_between(css, sel, "}") {
      Some(r) => r
      None => fail("missing rule: \{sel}")
    }
    assert_true(rule.contains("background-color: var(--ev-surface);"))
  }

  // Inline code is borderless mineral tint with deep forest text.
  let inline_code_rule = match extract_between(css, ".ev-inline-code {", "}") {
    Some(r) => r
    None => fail("missing .ev-inline-code CSS rule")
  }
  assert_true(inline_code_rule.contains("color: var(--ev-forest-deep);"))
  assert_false(inline_code_rule.contains("border: 1px solid"))

  // Diagram scroll wrapper avoids double nested card borders.
  let svg_scroll_rule = match extract_between(css, ".ev-svg-scroll {", "}") {
    Some(r) => r
    None => fail("missing .ev-svg-scroll CSS rule")
  }
  assert_true(svg_scroll_rule.contains("background-color: transparent;"))
  assert_true(svg_scroll_rule.contains("border: 0;"))

  // Quadrant borders align strictly with the 4-hue forest/mineral palette.
  let gains_rule = match extract_between(css, ".ev-quad-gains {", "}") {
    Some(r) => r
    None => fail("missing .ev-quad-gains CSS rule")
  }
  assert_true(gains_rule.contains("var(--ev-accent)"))
  let unknowns_rule = match extract_between(css, ".ev-quad-unknowns {", "}") {
    Some(r) => r
    None => fail("missing .ev-quad-unknowns CSS rule")
  }
  assert_true(unknowns_rule.contains("var(--ev-forest-deep)"))

  // Print mode keeps crisp white paper and black ink without dark-mode token duplication.
  let print_pos = find_substr(css, "@media print {", 0)
  assert_true(print_pos > 0)
  let print_block = slice_units(css, print_pos, css.length())
  assert_true(print_block.contains("background-color: #ffffff;"))
  assert_true(print_block.contains("color: #000000;"))

  // Flow edge labels keep a stroke halo to clear vertical connector lines.
  let edge_label_rule = match
    extract_between(css, ".ev-flow-edge-label {", "}") {
    Some(r) => r
    None => fail("missing .ev-flow-edge-label CSS rule")
  }
  assert_true(edge_label_rule.contains("paint-order: stroke;"))
  assert_true(edge_label_rule.contains("stroke: var(--ev-surface-alt);"))
  assert_true(edge_label_rule.contains("stroke-width: 4px;"))
  assert_true(edge_label_rule.contains("stroke-linejoin: round;"))

  // CSP SHA-256 hash still matches rendered <style> contents exactly.
  let html = @render.render_html(minimal_doc(), @ir.RenderOptions::default())
  assert_no_forbidden_patterns(html)
  let expected_hash = @crypto.sha256_utf8_base64(css)
  assert_true(html.contains("style-src-elem 'sha256-\{expected_hash}'"))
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
test "render_html suppresses redundant compare notice inside Lens 2 while preserving Lens 1 and Archive" {
  let cmp_alt : @ir.CompareBlock = {
    options: [{ key: "a", label: "Alpha", }, { key: "b", label: "Beta", }],
    criteria: [
      {
        name: "Safety",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Low("low"),
        ],
      },
    ],
    verdict: "a",
    verdict_index: 0,
    span: { line: 10, col: 1, },
  }
  let cmp_dec : @ir.CompareBlock = {
    options: [{ key: "c", label: "Gamma", }, { key: "d", label: "Delta", }],
    criteria: [
      {
        name: "Latency",
        ratings: [
          @ir.CompareRating::High("high"),
          @ir.CompareRating::Mid("mid"),
        ],
      },
    ],
    verdict: "c",
    verdict_index: 0,
    span: { line: 30, col: 1, },
  }
  let doc = minimal_doc(compares=[cmp_alt, cmp_dec], sections=[
    {
      kind: @ir.SectionKind::Decision,
      heading: "Decision",
      blocks: [
        @ir.Block::Paragraph([@ir.Inline::Text("Chosen design.")]),
        @ir.Block::Compare(cmp_dec),
      ],
    },
    {
      kind: @ir.SectionKind::Alternatives,
      heading: "Alternatives",
      blocks: [
        @ir.Block::Paragraph([@ir.Inline::Text("Comparison notes.")]),
        @ir.Block::Compare(cmp_alt),
      ],
    },
  ])
  let html = @render.render_html(doc, { expand_all: true, })
  assert_no_forbidden_patterns(html)
  let body = body_of(html)
  let notice = "Decision comparison matrix is displayed in the Alternatives lens."

  let panel1 = match
    extract_between(body, "id=\"ev-panel-1\"", "id=\"ev-panel-2\"") {
    Some(s) => s
    None => fail("missing panel 1")
  }
  assert_eq(count_substr(panel1, notice), 1)

  let panel2 = match
    extract_between(body, "id=\"ev-panel-2\"", "id=\"ev-panel-5\"") {
    Some(s) => s
    None => fail("missing panel 2")
  }
  assert_eq(count_substr(panel2, "<table class=\"ev-compare-table\">"), 2)
  assert_true(panel2.contains("Comparison notes."))
  assert_eq(count_substr(panel2, notice), 0)
  assert_false(panel2.contains("ev-compare-ref"))

  let archive = match
    extract_between(body, "<section class=\"ev-sections\"", "</section>") {
    Some(s) => s
    None => fail("missing source archive")
  }
  assert_eq(count_substr(archive, notice), 2)
}
