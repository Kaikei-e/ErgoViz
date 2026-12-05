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
fn assert_valid_tag_attributes(tag : String) -> Unit raise {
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
      i = close_quote + 1
    } else if attr_name != "open" {
      fail("unexpected boolean attribute " + attr_name + " in tag: " + tag)
    }
  }
}

///|
fn assert_no_forbidden_patterns(html : String) -> Unit raise {
  let forbidden = [
    "style=\"", "style='", "<script", "<link", "<img", "<foreignobject", "xlink:href",
    "<use ", "<animate", "<set ", "javascript:", "data:", "vbscript:", "url(", "@import",
    "frame-ancestors", "sandbox", "report-uri", "<details name=",
  ]
  for pat in forbidden {
    if contains_ci(html, pat) {
      fail("output must not contain forbidden pattern: " + pat)
    }
  }
  // Parse every HTML/SVG tag and verify strict double-quoted attributes and no style/on*.
  let len = html.length()
  let mut i = 0
  while i < len {
    if html.code_unit_at(i).to_int() == 0x3c {
      let tag_end = find_substr(html, ">", i + 1)
      assert_true(tag_end > i)
      let tag = slice_units(html, i, tag_end + 1)
      assert_valid_tag_attributes(tag)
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
) -> @ir.Frontmatter {
  {
    title,
    date: "2026-12-05",
    status,
    affected_components: ["compiler", "docs"],
    tags: ["html", "csp"],
    depends_on: ["000003", "000005"],
    supersedes: ["000002"],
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
  unknowns~ : Array[@ir.Block] = [],
  unknown_items~ : Array[String] = [],
  revisit_thresholds~ : Array[@ir.Block] = [],
  cons_tradeoffs~ : Array[@ir.Block] = [],
  audit~ : @ir.AuditSummary = empty_audit(),
) -> @ir.DocumentIR {
  {
    frontmatter,
    doc_title_h1: Some(frontmatter.title),
    sections,
    compares,
    trees,
    unknowns,
    unknown_items,
    revisit_thresholds,
    cons_tradeoffs,
    adr_refs: [],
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
test "builtin_stylesheet is safe, non-empty, and uses modern Baseline CSS" {
  let css = @render.builtin_stylesheet()
  assert_true(css.length() > 200)
  assert_false(contains_ci(css, "</style"))
  assert_false(contains_ci(css, "url("))
  assert_false(contains_ci(css, "@import"))
  assert_true(css.contains(":has("))
  assert_true(css.contains("grid"))
  assert_true(css.contains("subgrid"))
  assert_true(css.contains("container-type: inline-size"))
  assert_true(css.contains("@container"))
  assert_true(css.contains("prefers-color-scheme: dark"))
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
    ],
  }
  let doc = minimal_doc(
    frontmatter=fm,
    sections=[sec],
    compares=[cmp],
    trees=[compact_tree, large_tree],
    unknowns=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
    unknown_items=[payload],
    revisit_thresholds=[@ir.Block::Paragraph([@ir.Inline::Text(payload)])],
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
  // Compact SVG box labels and notes are safely escaped too
  assert_true(body.contains("A&lt;script&gt;"))
  assert_true(body.contains("N&quot;&#39;&amp;"))
  assert_true(body.contains("B&lt;/style&gt;"))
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
  assert_eq(count_substr(body, "<a "), 4)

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
test "render_html renders header statuses, unknowns salience, and revisit threshold on first screen" {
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

  assert_true(body.contains("<header class=\"ev-header\">"))
  assert_true(body.contains("ev-badge-status ev-status-proposed"))
  assert_true(
    body.contains(
      "<time class=\"ev-date\" datetime=\"2026-12-05\">2026-12-05</time>",
    ),
  )
  assert_true(body.contains("[[000003]]"))
  assert_true(body.contains("[[000005]]"))
  assert_true(body.contains("[[000002]]"))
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

  // Verify remaining lifecycle status badge classes and calm 0-unknown state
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
    assert_true(b.contains("ev-unknowns-clear"))
    assert_true(b.contains("<span class=\"ev-count-badge\">0</span>"))
    assert_true(b.contains("No explicit unknowns recorded."))
    assert_false(b.contains("Revisit Threshold"))
  }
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

  // Compare matrix must appear strictly before <details>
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
  // Surface tokens preserved verbatim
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

  // 2. Compact inline SVG branch (with two compact trees to verify distinct IDs)
  let html_compact = @render.render_html(
    minimal_doc(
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

  // Heading level clamping, empty inline heading fallback, code block without lang, pipe table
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
