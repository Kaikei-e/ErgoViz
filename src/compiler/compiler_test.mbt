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
fn contains_str(haystack : String, needle : String) -> Bool {
  find_substr(haystack, needle, 0) >= 0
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
  let s = find_substr(haystack, open_tag, 0)
  if s < 0 {
    return None
  }
  let content_start = s + open_tag.length()
  let e = find_substr(haystack, close_tag, content_start)
  if e < 0 {
    return None
  }
  Some(slice_units(haystack, content_start, e))
}

///|
fn extract_body(html : String) -> String {
  let idx = find_substr(html, "</head>", 0)
  if idx < 0 {
    return html
  }
  slice_units(html, idx + 7, html.length())
}

///|
fn has_diag_code(diags : Array[@ir.Diagnostic], code : String) -> Bool {
  for d in diags {
    if d.code == code {
      return true
    }
  }
  false
}

///|
fn base_valid_adr() -> String {
  (
    #|---
    #|title: Adopt deterministic compiler pipeline
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components:
    #|  - compiler
    #|  - docs
    #|tags:
    #|  - wasm
    #|depends-on:
    #|  - "000001"
    #|---
    #|# ADR-000099: Adopt deterministic compiler pipeline
    #|
    #|## Status
    #|
    #|Proposed.
    #|
    #|## Context
    #|
    #|Depends on [[000001]] for DocDag ADR validation.
    #|
    #|## Decision
    #|
    #|Use a two-layer pure compiler pipeline.
    #|
    #|## Consequences
    #|
    #|### Pros
    #|
    #|- Deterministic output across hosts.
    #|
    #|### Cons / Tradeoffs
    #|
    #|- Strict schema requires frontmatter discipline.
    #|
  )
}

///|
test "two-layer parse_and_validate + render_html matches compile output" {
  let src = base_valid_adr()
  let doc = match @compiler.parse_and_validate(src) {
    Ok(d) => d
    Err(diags) => fail("unexpected errors: " + @ir.diagnostics_to_json(diags))
  }
  let via_layers = @compiler.render_html(doc, @ir.RenderOptions::default())
  let via_compile = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(html) => html
    Err(diags) => fail("unexpected errors: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(via_layers, via_compile)
  assert_true(contains_str(via_compile, "<!DOCTYPE html>"))
  assert_true(
    contains_str(via_compile, "Adopt deterministic compiler pipeline"),
  )
  assert_true(contains_str(via_compile, "[[000001]]"))
}

///|
test "Plane 1 fail-closed rejects structural errors without generating HTML" {
  let missing_fm =
    #|## Status
    #|Proposed
    #|## Context
    #|Body
    #|## Decision
    #|Body
    #|## Consequences
    #|Body
  match @compiler.compile(missing_fm, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_FM_MISSING")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_MISSING"))
  }

  let bad_date =
    #|---
    #|title: Leap year check
    #|date: 2026-02-29
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|Dec
    #|## Consequences
    #|Cons
  match @compiler.compile(bad_date, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_FM_INVALID_DATE")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_INVALID_DATE"))
  }

  let unknown_key =
    #|---
    #|title: Unknown key
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|extra_field: nope
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|Dec
    #|## Consequences
    #|Cons
  match @compiler.compile(unknown_key, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_FM_UNKNOWN_KEY")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_UNKNOWN_KEY"))
  }

  let out_of_order =
    #|---
    #|title: Section order
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Decision
    #|Before context
    #|## Context
    #|Late context
    #|## Consequences
    #|End
  match @compiler.compile(out_of_order, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_SECTION_ORDER")
    Err(diags) => assert_true(has_diag_code(diags, "E_SECTION_ORDER"))
  }

  let col_mismatch =
    #|---
    #|title: Col mismatch
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Alpha
    #|  b: Beta
    #|criteria:
    #|  - Speed: [high]
    #|verdict: a
    #|```
    #|## Consequences
    #|Cons
  match @compiler.compile(col_mismatch, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_COMPARE_COL_MISMATCH")
    Err(diags) => assert_true(has_diag_code(diags, "E_COMPARE_COL_MISMATCH"))
  }

  let bad_verdict =
    #|---
    #|title: Unknown verdict
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Alpha
    #|  b: Beta
    #|criteria:
    #|  - Speed: [high, low]
    #|verdict: nonexistent
    #|```
    #|## Consequences
    #|Cons
  match @compiler.compile(bad_verdict, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_COMPARE_UNKNOWN_VERDICT")
    Err(diags) => assert_true(has_diag_code(diags, "E_COMPARE_UNKNOWN_VERDICT"))
  }

  let empty_tree =
    #|---
    #|title: Empty tree
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|```ev-tree
    #|title: Root
    #|children: []
    #|```
    #|## Consequences
    #|Cons
  match @compiler.compile(empty_tree, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_TREE_EMPTY_CHILDREN")
    Err(diags) => assert_true(has_diag_code(diags, "E_TREE_EMPTY_CHILDREN"))
  }

  let bad_ref =
    #|---
    #|title: Bad ref
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|See [[123]] for details.
    #|## Decision
    #|Dec
    #|## Consequences
    #|Cons
  match @compiler.compile(bad_ref, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected E_INVALID_ADR_REF")
    Err(diags) => assert_true(has_diag_code(diags, "E_INVALID_ADR_REF"))
  }

  let yaml_anchor =
    #|---
    #|title: &anchor Anchored title
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|Dec
    #|## Consequences
    #|Cons
  match @compiler.compile(yaml_anchor, @ir.RenderOptions::default()) {
    Ok(_) => fail("expected YAML anchor rejection")
    Err(diags) => assert_true(!diags.is_empty())
  }
}

///|
test "Plane 2 fail-open accepts unknown ratings and both English and Japanese Unknowns headings" {
  let en_src =
    #|---
    #|title: Uncertainty handling
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Benchmark pending.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Linear WASM
    #|  b: WasmGC
    #|criteria:
    #|  - Portability: [high, mid]
    #|  - Memory footprint: [?, high]
    #|verdict: a
    #|```
    #|## Consequences
    #|### Unknowns
    #|- Exact memory overhead under 10k-line ADRs.
    #|- Safari print expansion behavior.
    #|### Revisit Threshold
    #|- Revisit if memory exceeds 64 MiB.
  let en_html = match @compiler.compile(en_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let en_body = extract_body(en_html)
  assert_true(contains_str(en_body, "ev-unknowns-active"))
  // 2 unknown items + 1 `?` cell = 3
  assert_true(contains_str(en_body, "<span class=\"ev-count-badge\">3</span>"))
  assert_true(
    contains_str(en_body, "1 unknown rating cell (?) in decision matrices."),
  )
  assert_true(contains_str(en_body, "ev-rating-unknown"))
  assert_true(contains_str(en_body, "ev-pip-unknown"))
  assert_true(contains_str(en_body, "ev-revisit-card"))
  assert_true(contains_str(en_body, "Revisit if memory exceeds 64 MiB."))

  let jp_src =
    #|---
    #|title: 不確実性の可視化
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|検証中。
    #|## Decision
    #|```ev-compare
    #|options:
    #|  wasm: 線形 WASM
    #|  gc: WasmGC
    #|criteria:
    #|  - 可搬性: [高, 中]
    #|  - 速度: [?, ?]
    #|verdict: wasm
    #|```
    #|## Consequences
    #|### 未確認
    #|- 大規模文書でのピークメモリ使用量。
    #|### 決定を覆す条件（Threshold）
    #|- ピークメモリが 64 MiB を超えた場合。
  let jp_html = match @compiler.compile(jp_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let jp_body = extract_body(jp_html)
  assert_true(contains_str(jp_body, "ev-unknowns-active"))
  // 1 unknown item + 2 `?` cells = 3
  assert_true(contains_str(jp_body, "<span class=\"ev-count-badge\">3</span>"))
  assert_true(
    contains_str(jp_body, "2 unknown rating cells (?) in decision matrices."),
  )
  assert_true(contains_str(jp_body, "ev-revisit-card"))
  assert_true(
    contains_str(jp_body, "ピークメモリが 64 MiB を超えた場合。"),
  )
}

///|
test "ev-compare weak cell and uncritical verdict audit signals are mutually exclusive" {
  // Case 1: All-High verdict + empty Cons / Tradeoffs -> fires audit notice, no weak cell.
  let uncritical_src =
    #|---
    #|title: Uncritical verdict check
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Evaluating options.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, mid]
    #|  - Safety: [高, 低]
    #|verdict: a
    #|```
    #|## Consequences
    #|### Cons / Tradeoffs
    #|- なし
  let uncritical_html = match
    @compiler.compile(uncritical_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let uncritical_body = extract_body(uncritical_html)
  assert_true(contains_str(uncritical_body, "<aside class=\"ev-audit-notice\""))
  assert_false(contains_str(uncritical_body, "ev-cell-weak"))

  // Case 2: All-High verdict + populated Cons / Tradeoffs -> suppresses audit notice.
  let balanced_src =
    #|---
    #|title: Balanced verdict check
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Evaluating options.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [high, mid]
    #|  - Safety: [高, 低]
    #|verdict: a
    #|```
    #|## Consequences
    #|### Cons / Tradeoffs
    #|- Requires maintaining a dedicated parser.
  let balanced_html = match
    @compiler.compile(balanced_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let balanced_body = extract_body(balanced_html)
  assert_false(contains_str(balanced_body, "ev-audit-notice"))
  assert_false(contains_str(balanced_body, "ev-cell-weak"))

  // Case 3: Weak cell present (even with empty Cons / Tradeoffs) -> weak cell fires, audit notice suppressed.
  let weak_src =
    #|---
    #|title: Weak cell check
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Evaluating options.
    #|## Decision
    #|```ev-compare
    #|options:
    #|  a: Option A
    #|  b: Option B
    #|criteria:
    #|  - Speed: [mid, high]
    #|  - Cost: [low, mid]
    #|verdict: a
    #|```
    #|## Consequences
    #|### Cons / Tradeoffs
    #|- none
  let weak_html = match
    @compiler.compile(weak_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let weak_body = extract_body(weak_html)
  assert_true(contains_str(weak_body, "ev-cell-weak"))
  assert_true(contains_str(weak_body, "ev-weak-badge"))
  assert_false(contains_str(weak_body, "ev-audit-notice"))
}

///|
test "all three ev-tree forms render cleanly (flat list, compact SVG, large HTML+CSS ortho)" {
  let src =
    #|---
    #|title: Three tree forms
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Testing all three tree renderers.
    #|## Decision
    #|```ev-tree
    #|title: Flat Checklist
    #|children:
    #|  - Parse YAML
    #|  - label: Render HTML
    #|    note: Zero-JS
    #|```
    #|
    #|```ev-tree
    #|title: Pipeline
    #|children:
    #|  - label: Layer 1
    #|    children:
    #|      - YAML
    #|      - Markdown
    #|  - label: Layer 2
    #|    note: Pure
    #|    children:
    #|      - HTML
    #|      - SVG
    #|```
    #|
    #|```ev-tree
    #|title: 日本語の非常に長いルート見出しを持つ大規模ツリー構造の検証テスト
    #|children:
    #|  - label: 日本語の非常に長いラベルを持つ子ノードでありコンパクトSVG閾値を超える要素
    #|    note: 補足説明も長文で HTML+CSS 直交ツリーへフォールバックする
    #|    children:
    #|      - 孫ノードの日本語詳細ラベル記述
    #|      - もう一つの孫ノードの日本語詳細ラベル記述
    #|```
    #|## Consequences
    #|All three tree forms verified.
  let html = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  let body = extract_body(html)
  // 1. Flat list
  assert_true(contains_str(body, "ev-tree-flat"))
  assert_true(contains_str(body, "ev-flat-list"))
  // 2. Compact inline SVG with SVG-AAM semantics
  assert_true(contains_str(body, "ev-tree-compact"))
  assert_true(contains_str(body, "<svg class=\"ev-tree-svg\" role=\"img\""))
  assert_true(
    contains_str(body, "aria-labelledby=\"ev-tree-title-1 ev-tree-desc-1\""),
  )
  assert_true(
    contains_str(body, "<title id=\"ev-tree-title-1\">Pipeline</title>"),
  )
  assert_true(contains_str(body, "<desc id=\"ev-tree-desc-1\">"))
  // Exactly one compact SVG tree (large Japanese tree must use HTML+CSS ortho).
  assert_eq(count_substr(body, "<svg class=\"ev-tree-svg\""), 1)
  // 3. Large Japanese HTML+CSS orthogonal tree
  assert_true(contains_str(body, "ev-tree-large"))
  assert_true(contains_str(body, "ev-tree-ortho"))
}

///|
test "XSS, RAWTEXT breakout, and unsafe URL schemes are structurally neutralized" {
  let adversarial =
    #|---
    #|title: "</style><script>alert(1)</script> & Title"
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Raw HTML: <img src=x onerror=alert(1)> and </style><script>evil()</script>.
    #|
    #|Unsafe links: [js1](javascript:alert(1)), [js2](JavaScript:alert(1)), [js3](java	script:alert(1)), [data](data:text/html,hi), [vb](vbscript:msgbox).
    #|
    #|Safe links: [Spec](https://example.com/spec?a=1&b=2) and [Local](#decision).
    #|## Decision
    #|Neutralize all untrusted markup.
    #|## Consequences
    #|No scripts or inline styles emitted.
  let html = match
    @compiler.compile(adversarial, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("expected Ok, got " + @ir.diagnostics_to_json(diags))
  }
  assert_false(contains_ci(html, "<script"))
  assert_false(contains_ci(html, "<img"))
  assert_false(contains_ci(html, "javascript:"))
  assert_false(contains_ci(html, "data:"))
  assert_false(contains_ci(html, "vbscript:"))
  assert_false(contains_ci(html, "style=\""))
  assert_false(contains_ci(html, "<foreignobject"))
  assert_false(contains_ci(html, "xlink:href"))
  assert_false(contains_ci(html, "<animate"))
  assert_false(contains_ci(html, "<set"))
  assert_eq(count_substr(html, "</style>"), 1)
  assert_true(
    contains_str(html, "&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;"),
  )
  assert_true(contains_str(html, "&lt;img src=x onerror=alert(1)&gt;"))
  let body = extract_body(html)
  assert_eq(count_substr(body, "<span class=\"ev-blocked-link\">"), 5)
  assert_true(
    contains_str(
      html, "<a class=\"ev-link ev-link-external\" href=\"https://example.com/spec?a=1&amp;b=2\" rel=\"noopener noreferrer\">Spec</a>",
    ),
  )
  assert_true(
    contains_str(
      html, "<a class=\"ev-link ev-link-fragment\" href=\"#decision\">Local</a>",
    ),
  )
}

///|
test "expand_all option controls open attribute on all details elements" {
  let src = base_valid_adr()
  let collapsed = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let expanded = match @compiler.compile(src, { expand_all: true, }) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(count_substr(collapsed, "<details class=\"ev-section\">"), 4)
  assert_eq(count_substr(collapsed, "<details class=\"ev-section\" open>"), 0)
  assert_eq(count_substr(expanded, "<details class=\"ev-section\" open>"), 4)
  assert_eq(count_substr(expanded, "<details class=\"ev-section\">"), 0)
  assert_false(contains_ci(collapsed, "<details name="))
  assert_false(contains_ci(expanded, "<details name="))
}

///|
test "CSP meta tag is first child of head and matches SHA-256 of builtin style block" {
  let html = match
    @compiler.compile(base_valid_adr(), @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_true(
    contains_str(
      html, "<head><meta http-equiv=\"Content-Security-Policy\" content=\"",
    ),
  )
  let csp = match
    extract_between(
      html, "<meta http-equiv=\"Content-Security-Policy\" content=\"", "\">",
    ) {
    Some(v) => v
    None => fail("missing CSP meta tag")
  }
  let css = match extract_between(html, "<style>", "</style>") {
    Some(v) => v
    None => fail("missing style block")
  }
  let expected_hash = @crypto.sha256_utf8_base64(css)
  assert_true(
    contains_str(csp, "style-src-elem 'sha256-" + expected_hash + "'"),
  )
  assert_true(contains_str(csp, "style-src-attr 'none'"))
  assert_true(contains_str(csp, "script-src 'none'"))
  assert_true(contains_str(csp, "base-uri 'none'"))
  assert_true(contains_str(csp, "form-action 'none'"))
  assert_false(contains_str(csp, "frame-ancestors"))
  assert_false(contains_str(csp, "sandbox"))
  assert_false(contains_str(csp, "report-uri"))
  assert_false(contains_str(csp, "'unsafe-inline'"))
  assert_false(contains_str(csp, "'unsafe-eval'"))
}

///|
test "compile output is byte-deterministic across repeated calls and line endings" {
  let lf_src = base_valid_adr()
  let out1 = match @compiler.compile(lf_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let out2 = match @compiler.compile(lf_src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(out1, out2)

  // Convert LF to CRLF and prepend UTF-8 BOM: compiled HTML must be identical.
  let buf = StringBuilder()
  buf.write_char('\u{feff}')
  for ch in lf_src {
    if ch == '\n' {
      buf.write_string("\r\n")
    } else {
      buf.write_char(ch)
    }
  }
  let crlf_bom_out = match
    @compiler.compile(buf.to_string(), @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(out1, crlf_bom_out)
}

///|
test "nested lists, placeholder Unknowns, table Unknowns badge, and hardened mailto/space URLs" {
  let nested_and_clear =
    #|---
    #|title: Nested list and placeholder unknowns
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Bad links: [crlf](mailto:user@example.com?subject=x%0d%0aBcc:evil@example.com) and [space](https://example.com/a b).
    #|## Decision
    #|1. **Heading**:
    #|   - Sub A
    #|   - Sub B
    #|2. **Second item**
    #|## Consequences
    #|### 未確認
    #|- なし
  let html = match
    @compiler.compile(nested_and_clear, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let body = extract_body(html)
  assert_true(
    contains_str(
      body, "<ol class=\"ev-list ev-list-ordered\"><li><strong>Heading</strong>:<ul class=\"ev-list\"><li>Sub A</li><li>Sub B</li></ul></li><li><strong>Second item</strong></li></ol>",
    ),
  )
  assert_true(contains_str(body, "ev-unknowns-clear"))
  assert_false(contains_str(body, "ev-unknowns-active"))
  assert_true(contains_str(body, "<span class=\"ev-count-badge\">0</span>"))
  assert_true(contains_str(body, "<span class=\"ev-blocked-link\">crlf</span>"))
  assert_true(
    contains_str(body, "<span class=\"ev-blocked-link\">space</span>"),
  )

  let table_unknowns =
    #|---
    #|title: Table unknowns badge
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed
    #|## Context
    #|Ctx
    #|## Decision
    #|Dec
    #|## Consequences
    #|### Unknowns
    #|| Metric | Status |
    #|| --- | --- |
    #|| Memory | Pending |
    #|| Latency | Pending |
  let table_html = match
    @compiler.compile(table_unknowns, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let table_body = extract_body(table_html)
  assert_true(contains_str(table_body, "ev-unknowns-active"))
  assert_true(
    contains_str(table_body, "<span class=\"ev-count-badge\">2</span>"),
  )
}

///|
fn ergoviz_config_yaml() -> String {
  (
    #|preset: adr
    #|dir: docs/ADR
    #|id_width: 6
    #|filename: "{id}.md"
    #|template: docs/ADR/template.md
    #|status_values: [proposed, accepted, superseded, withdrawn]
    #|acyclic_union: true
    #|references:
    #|  dangling: error
    #|  pattern: '^(?i)(?:adr-?)?(\d{6})$'
    #|  scan: [body, frontmatter]
    #|sections:
    #|  required: ["Status", "Context", "Decision", "Consequences"]
    #|  level: 2
    #|  ordered: true
    #|fields:
    #|  title:
    #|    required: true
    #|  date:
    #|    required: true
    #|  affected_components:
    #|    type: list
    #|    required: true
    #|    min_items: 1
    #|    one_of: [compiler, harness, docs, ci, tooling, repo-wide]
    #|  tags:
    #|    type: list
    #|structural:
    #|  missing_frontmatter: error
    #|rules:
    #|  - name: status_drift
    #|    severity: error
    #|    when:
    #|      via_inbound:
    #|        edge: supersedes
    #|        attr:
    #|          status: { subset_of: [accepted, superseded] }
    #|      attr:
    #|        status: { not: superseded }
    #|    message: "has inbound supersedes but status is not superseded"
    #|
  )
}

///|
test "compile_with_config parity between compile, empty config, and ErgoViz docdag.yaml" {
  let src = base_valid_adr()
  let opts = @ir.RenderOptions::default()
  let baseline = match @compiler.compile(src, opts) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let empty_cfg_out = match @compiler.compile_with_config(src, "", opts) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let ergoviz_cfg_out = match
    @compiler.compile_with_config(src, ergoviz_config_yaml(), opts) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(empty_cfg_out, baseline)
  assert_eq(ergoviz_cfg_out, baseline)

  // Explicit two-layer schema pipeline matches compile_with_config byte-for-byte.
  let schema = match @compiler.parse_docdag_schema(ergoviz_config_yaml()) {
    Ok(s) => s
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let ir = match @compiler.parse_and_validate_with_schema(src, schema) {
    Ok(d) => d
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let via_schema = match @compiler.compile_with_schema(src, schema, opts) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(@compiler.render_html(ir, opts), baseline)
  assert_eq(via_schema, baseline)
}

///|
test "compile_with_config compiles 4-digit Japanese ADR and safely escapes custom status XSS" {
  let jp_cfg =
    #|preset: adr
    #|id_width: 4
    #|status_values:
    #|  - accepted
    #|  - "draft\" onclick=\"alert(1)\"><script>evil()</script>"
    #|sections:
    #|  required:
    #|    - "ステータス|Status"
    #|    - "コンテキスト|背景"
    #|    - "決定"
    #|    - "影響とトレードオフ|帰結"
    #|  level: 2
    #|  ordered: true
  let jp_adr =
    #|---
    #|title: 外部リポジトリの4桁ADR
    #|date: 2026-06-15
    #|status: "draft\" onclick=\"alert(1)\"><script>evil()</script>"
    #|depends-on: ["0049"]
    #|---
    #|## ステータス
    #|Draft
    #|## 背景
    #|前提は [[0049]] を参照。
    #|## 決定
    #|設定注入を使う。
    #|## 影響とトレードオフ
    #|### 未確認
    #|- 長文日本語の折り返し確認。
    #|### 決定を覆す条件
    #|- 遅延が 100ms を超えた場合。
  let html = match
    @compiler.compile_with_config(jp_adr, jp_cfg, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let body = extract_body(html)
  assert_true(contains_str(body, "ev-badge-status ev-status-custom"))
  assert_true(
    contains_str(
      body, "&quot; onclick=&quot;alert(1)&quot;&gt;&lt;script&gt;evil()&lt;/script&gt;",
    ),
  )
  assert_false(contains_ci(html, "<script"))
  assert_false(contains_ci(body, "onclick=\"alert(1)"))
  assert_true(contains_str(body, "[[0049]]"))
  assert_true(contains_str(body, "ev-unknowns-active"))
  assert_true(contains_str(body, "ev-revisit-card"))
  assert_true(contains_str(body, "遅延が 100ms を超えた場合。"))

  // Invalid config fails closed without producing HTML.
  match
    @compiler.compile_with_config(
      jp_adr,
      "preset: spec\n",
      @ir.RenderOptions::default(),
    ) {
    Ok(_) => fail("expected E_CONFIG_UNSUPPORTED_PRESET")
    Err(diags) =>
      assert_true(has_diag_code(diags, "E_CONFIG_UNSUPPORTED_PRESET"))
  }
}
