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
fn find_duplicate_html_id(html : String) -> String? {
  let body = extract_body(html)
  let len = body.length()
  let seen : Map[String, Bool] = Map([])
  let mut i : Int32 = 0
  while i < len {
    if body.code_unit_at(i).to_int() != 0x3c {
      i += 1
      continue
    }
    i += 1
    let mut in_quote = false
    while i < len {
      let cu = body.code_unit_at(i).to_int()
      if cu == 0x22 {
        in_quote = !in_quote
        i += 1
        continue
      }
      if !in_quote && cu == 0x3e {
        i += 1
        break
      }
      if !in_quote &&
        cu == 0x20 &&
        i + 4 < len &&
        body.code_unit_at(i + 1).to_int() == 0x69 &&
        body.code_unit_at(i + 2).to_int() == 0x64 &&
        body.code_unit_at(i + 3).to_int() == 0x3d &&
        body.code_unit_at(i + 4).to_int() == 0x22 {
        let val_start = i + 5
        let mut val_end = val_start
        while val_end < len && body.code_unit_at(val_end).to_int() != 0x22 {
          val_end += 1
        }
        let id_val = slice_units(body, val_start, val_end)
        if id_val.is_empty() || seen.contains(id_val) {
          return Some(id_val)
        }
        seen[id_val] = true
        i = val_end + 1
        continue
      }
      i += 1
    }
  }
  None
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
  assert_true(
    contains_str(
      via_compile, "<a class=\"ev-adr-ref\" href=\"#ev-ref-000001\">000001</a>",
    ),
  )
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
  let en_header = match
    extract_between(en_body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let en_unknowns_panel = match
    extract_between(en_header, "ev-open-unknowns", "</div>") {
    Some(u) => u
    None => fail("missing ev-open-unknowns in header")
  }
  // 2 unknown items + 1 `?` cell = 3
  assert_true(
    contains_str(en_unknowns_panel, "<span class=\"ev-open-count\">3</span>"),
  )
  assert_true(
    contains_str(en_unknowns_panel, "1 cell rated ? in the comparison"),
  )
  assert_true(contains_str(en_unknowns_panel, "href=\"#ev-cmp-1\""))
  assert_true(contains_str(en_body, "ev-rating-unknown"))
  assert_true(contains_str(en_body, "ev-pip-unknown"))
  let en_revisit_panel = match
    extract_between(en_header, "ev-open-revisit", "</div>") {
    Some(r) => r
    None => fail("missing ev-open-revisit in header")
  }
  assert_true(
    contains_str(en_revisit_panel, "Revisit if memory exceeds 64 MiB."),
  )
  assert_true(contains_str(en_body, "class=\"ev-ledger\""))
  assert_true(contains_str(en_body, "ev-entry-unknown"))
  assert_true(contains_str(en_body, "ev-entry-revisit"))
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
  let jp_header = match
    extract_between(jp_body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let jp_unknowns_panel = match
    extract_between(jp_header, "ev-open-unknowns", "</div>") {
    Some(u) => u
    None => fail("missing ev-open-unknowns in header")
  }
  // 1 unknown item + 2 `?` cells = 3
  assert_true(
    contains_str(jp_unknowns_panel, "<span class=\"ev-open-count\">3</span>"),
  )
  assert_true(
    contains_str(jp_unknowns_panel, "2 cells rated ? in the comparison"),
  )
  assert_true(contains_str(jp_unknowns_panel, "href=\"#ev-cmp-1\""))
  let jp_revisit_panel = match
    extract_between(jp_header, "ev-open-revisit", "</div>") {
    Some(r) => r
    None => fail("missing ev-open-revisit in header")
  }
  assert_true(
    contains_str(
      jp_revisit_panel, "ピークメモリが 64 MiB を超えた場合。",
    ),
  )
  assert_true(contains_str(jp_body, "class=\"ev-ledger\""))
  assert_true(contains_str(jp_body, "ev-entry-unknown"))
  assert_true(contains_str(jp_body, "ev-entry-revisit"))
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
  assert_true(contains_str(body, "ev-figure ev-tree-figure ev-tree-flat"))
  assert_true(contains_str(body, "ev-figure-caption"))
  assert_true(contains_str(body, "ev-flat-list"))
  // 2. Compact inline SVG with SVG-AAM semantics, rendered once
  assert_true(contains_str(body, "ev-figure ev-tree-figure ev-tree-compact"))
  assert_true(contains_str(body, "ev-svg-scroll"))
  assert_true(contains_str(body, "<svg class=\"ev-tree-svg\" role=\"img\""))
  assert_true(
    contains_str(body, "aria-labelledby=\"ev-tree-title-1 ev-tree-desc-1\""),
  )
  assert_true(
    contains_str(body, "<title id=\"ev-tree-title-1\">Pipeline</title>"),
  )
  assert_true(contains_str(body, "<desc id=\"ev-tree-desc-1\">"))
  assert_eq(count_substr(body, "<svg class=\"ev-tree-svg\""), 1)
  assert_eq(count_substr(body, "id=\"ev-tree-title-1\""), 1)
  assert_eq(find_duplicate_html_id(html), None)
  // 3. Large Japanese HTML+CSS orthogonal tree
  assert_true(contains_str(body, "ev-figure ev-tree-figure ev-tree-large"))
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
  // 5 blocked links render once in the single continuous document.
  assert_eq(count_substr(body, "<span class=\"ev-blocked-link\">"), 5)
  assert_eq(find_duplicate_html_id(html), None)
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
  let src =
    #|---
    #|title: Expand all details elements
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|depends-on: ["000001", "000002", "000003", "000004", "000005", "000006", "000007"]
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|Details check.
    #|## Decision
    #|### 1. First clause
    #|Clause one.
    #|### 2. Second clause
    #|Clause two.
    #|## Consequences
    #|No runtime JS.
  let collapsed = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let expanded = match @compiler.compile(src, { expand_all: true, }) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(count_substr(collapsed, "<details class=\"ev-meta-more\">"), 1)
  assert_eq(count_substr(collapsed, "<details class=\"ev-index-more\">"), 1)
  assert_eq(count_substr(collapsed, " open>"), 0)
  assert_eq(count_substr(expanded, "<details class=\"ev-meta-more\" open>"), 1)
  assert_eq(count_substr(expanded, "<details class=\"ev-index-more\" open>"), 1)
  assert_eq(count_substr(expanded, "<details class=\"ev-meta-more\">"), 0)
  assert_eq(count_substr(expanded, "<details class=\"ev-index-more\">"), 0)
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
      body, "<ol class=\"ev-list ev-list-ordered ev-lead-list\"><li class=\"ev-lead-row\" id=\"ev-s3-b1-i1\"><div class=\"ev-lead-key\"><strong>Heading</strong></div><div class=\"ev-lead-val\"><ul class=\"ev-list\"><li>Sub A</li><li>Sub B</li></ul></div></li><li class=\"ev-lead-row ev-lead-row-plain\" id=\"ev-s3-b1-i2\"><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><strong>Second item</strong></p></div></li></ol>",
    ),
  )
  assert_true(
    contains_str(
      body, "<div class=\"ev-open ev-open-unknowns ev-open-none\"><p class=\"ev-open-title\"><span>No unknowns recorded</span></p></div>",
    ),
  )
  assert_false(contains_str(body, "ev-open-count"))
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
  let table_header = match
    extract_between(table_body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let table_unk_panel = match
    extract_between(table_header, "ev-open-unknowns", "</div>") {
    Some(u) => u
    None => fail("missing ev-open-unknowns in header")
  }
  assert_true(
    contains_str(table_unk_panel, "<span class=\"ev-open-count\">2</span>"),
  )
  assert_true(contains_str(table_body, "class=\"ev-ledger\""))
  assert_true(contains_str(table_body, "ev-entry-unknown"))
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
  assert_true(contains_str(body, "ev-lineage ev-is-other"))
  assert_true(contains_str(body, "class=\"ev-state-word\""))
  assert_false(contains_str(body, "ev-state-note"))
  assert_true(
    contains_str(
      body, "&quot; onclick=&quot;alert(1)&quot;&gt;&lt;script&gt;evil()&lt;/script&gt;",
    ),
  )
  assert_false(contains_ci(html, "<script"))
  assert_false(contains_ci(body, "onclick=\"alert(1)"))
  assert_true(
    contains_str(body, "<a class=\"ev-adr-ref\" href=\"#ev-ref-0049\">0049</a>"),
  )
  let header = match
    extract_between(body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let unk_panel = match extract_between(header, "ev-open-unknowns", "</div>") {
    Some(u) => u
    None => fail("missing ev-open-unknowns in header")
  }
  assert_true(contains_str(unk_panel, "<span class=\"ev-open-count\">1</span>"))
  assert_true(
    contains_str(unk_panel, "長文日本語の折り返し確認。"),
  )
  let rev_panel = match extract_between(header, "ev-open-revisit", "</div>") {
    Some(r) => r
    None => fail("missing ev-open-revisit in header")
  }
  assert_true(contains_str(rev_panel, "遅延が 100ms を超えた場合。"))
  assert_true(contains_str(body, "class=\"ev-ledger\""))
  assert_true(contains_str(body, "ev-entry-unknown"))
  assert_true(contains_str(body, "ev-entry-revisit"))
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

///|
test "compile renders ev-flow swimlanes and ev-metrics with clamped threshold and unique IDs" {
  let src =
    #|---
    #|title: Staged rollout flow and latency metrics
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|depends-on: ["000001"]
    #|supersedes: ["000002"]
    #|---
    #|## Status
    #|Proposed.
    #|
    #|## Context
    #|Baseline measurements referencing [[000001]] and [[000003]].
    #|
    #|```ev-metrics
    #|title: Compile Stage Latency
    #|unit: ms
    #|breakdown:
    #|  - label: Parse
    #|    value: 120.5
    #|    tone: accent
    #|  - label: Validate
    #|    value: 85.25
    #|    tone: ok
    #|  - label: Render
    #|    value: 250.25
    #|    tone: warn
    #|bars:
    #|  - label: Median
    #|    value: 180
    #|    tone: ok
    #|  - label: p95 Range
    #|    min: 240
    #|    max: 456
    #|    note: Warm cache
    #|    tone: accent
    #|threshold:
    #|  value: 10000
    #|  label: Hard SLA
    #|```
    #|
    #|## Decision
    #|Adopt a gated migration across dual lanes.
    #|
    #|```ev-flow
    #|title: Migration Plan
    #|lanes:
    #|  - id: cli
    #|    label: CLI Host
    #|  - id: wasm
    #|    label: WASM Core
    #|steps:
    #|  - id: start
    #|    label: Shadow Build
    #|    lane: cli
    #|    kind: start
    #|    zone: reversible
    #|  - id: parity
    #|    label: Dual-Host Check
    #|    lane: wasm
    #|    kind: step
    #|    zone: reversible
    #|    note: Byte SHA-256
    #|  - id: gate1
    #|    label: Cutover Gate
    #|    lane: cli
    #|    kind: gate
    #|    zone: gate
    #|  - id: prod
    #|    label: Drop Legacy
    #|    lane: wasm
    #|    kind: end
    #|    zone: irreversible
    #|edges:
    #|  - from: start
    #|    to: parity
    #|    label: verify
    #|  - from: parity
    #|    to: gate1
    #|  - from: gate1
    #|    to: prod
    #|    label: approved
    #|```
    #|
    #|## Consequences
    #|No runtime JS required.
  let collapsed = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_true(contains_str(collapsed, "<html lang=\"en\">"))
  assert_eq(find_duplicate_html_id(collapsed), None)
  let body = extract_body(collapsed)
  // ev-flow renders once as an HTML ordered track list (no SVG, no lanes SVG).
  assert_eq(count_substr(body, "ev-flow-figure"), 1)
  assert_eq(count_substr(body, "ev-flow-svg"), 0)
  assert_true(contains_str(body, "ev-track ev-track-row ev-track-4"))
  assert_true(contains_str(body, "ev-stage-reversible"))
  assert_true(contains_str(body, "ev-stage-gate"))
  assert_true(contains_str(body, "ev-stage-irreversible"))
  assert_true(contains_str(body, "ev-stage-kind-start"))
  assert_true(contains_str(body, "ev-stage-kind-step"))
  assert_true(contains_str(body, "ev-stage-kind-gate"))
  assert_true(contains_str(body, "ev-stage-kind-end"))
  assert_true(contains_str(body, "<p class=\"ev-stage-zone\">Reversible</p>"))
  assert_true(contains_str(body, "<p class=\"ev-stage-zone\">Gate</p>"))
  assert_true(contains_str(body, "<p class=\"ev-stage-zone\">Irreversible</p>"))
  assert_true(contains_str(body, "<p class=\"ev-stage-note\">Byte SHA-256</p>"))
  assert_true(contains_str(body, "<p class=\"ev-stage-lane\">CLI Host</p>"))
  assert_true(contains_str(body, "<p class=\"ev-stage-lane\">WASM Core</p>"))
  assert_true(
    contains_str(
      body, "<p class=\"ev-stage-next\">Next: Dual-Host Check (verify)</p>",
    ),
  )
  assert_true(
    contains_str(
      body, "<p class=\"ev-stage-next\">Next: Drop Legacy (approved)</p>",
    ),
  )
  // ev-metrics renders once as HTML tables + band/bar SVGs with beyond-scale threshold note.
  assert_eq(count_substr(body, "ev-metrics-figure"), 1)
  assert_true(contains_str(body, "<span class=\"ev-figure-unit\">(ms)</span>"))
  assert_eq(count_substr(body, "<svg class=\"ev-metric-stack\""), 1)
  assert_true(contains_str(body, "<table class=\"ev-metric-table\">"))
  assert_true(
    contains_str(body, "<table class=\"ev-metric-table ev-metric-bars\">"),
  )
  assert_eq(count_substr(body, "<svg class=\"ev-metric-bar\""), 2)
  assert_true(contains_str(body, "240\u{2013}456 ms"))
  assert_true(
    contains_str(body, "<span class=\"ev-metric-note\">Warm cache</span>"),
  )
  assert_true(
    contains_str(
      body, "<p class=\"ev-metric-limit\">Limit: Hard SLA, 10000 ms (beyond this scale)</p>",
    ),
  )
  assert_eq(count_substr(body, "ev-metric-threshold"), 0)
  // No dependency graph SVG.
  assert_eq(count_substr(body, "ev-dep-svg"), 0)

  let expanded = match @compiler.compile(src, { expand_all: true, }) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(find_duplicate_html_id(expanded), None)
}

///|
test "compile extracts Japanese bold-lead slots, deduplicates unknowns, and nests GFM tables in lists" {
  let src =
    #|---
    #|title: 日本語スロット抽出と箇条書き内テーブルの統合テスト
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|depends-on: ["000001"]
    #|---
    #|## Status
    #|Proposed.
    #|
    #|## Context
    #|- **計測サマリ：** 以下の表を参照。
    #|
    #|  | 項目 | 値 |
    #|  | --- | --- |
    #|  | 変換時間 | 120 ms |
    #|  | バイナリ | 180 KiB |
    #|
    #|- **確かめていないこと。** 巨大文書でのメモリ上限。
    #|- **懸念点：** 許可リスト外のキーは未確認件数に含めない。
    #|
    #|## Decision
    #|明示許可リストのみでスロットを抽出する。
    #|
    #|```ev-compare
    #|options:
    #|  a: 厳格許可リスト
    #|  b: 自由文推測
    #|criteria:
    #|  - 決定論: [高, 低]
    #|  - 監査性: [高, 低]
    #|verdict: a
    #|```
    #|
    #|## Consequences
    #|- **得るもの：** 認識的ドリフトのない 4 象限ボード。
    #|- **失うもの：** 許可リスト外の表記は原文のみに表示される。
    #|- **引き受けるリスク：** 日本語見出しの語彙拡張は新 ADR が必要。
    #|- **確かめていないこと。** 巨大文書でのメモリ上限。
    #|  - 巨大文書でのメモリ上限。
    #|  - 印刷時の長表折り返し挙動。
    #|- **今後の検証ゲート：** 1000 件コーパスでの変換時間を計測する。
  let html = match @compiler.compile(src, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_true(contains_str(html, "<html lang=\"ja\">"))
  assert_eq(find_duplicate_html_id(html), None)
  let body = extract_body(html)
  // Nested GFM table rendered as <table> inside list item, never flattened to raw pipe text.
  assert_true(contains_str(body, "<table class=\"ev-md-table\">"))
  assert_true(contains_str(body, "<td>120 ms</td>"))
  assert_false(contains_str(body, "| --- |"))
  // Bold-lead 2-column list remains in Context.
  assert_true(contains_str(body, "ev-lead-list"))
  // Exact 2 unique unknowns (duplicate inline/nested item collapsed; non-allowlisted key excluded) in header.
  let header = match
    extract_between(body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  let unk_panel = match extract_between(header, "ev-open-unknowns", "</div>") {
    Some(u) => u
    None => fail("missing ev-open-unknowns in header")
  }
  assert_true(contains_str(unk_panel, "<span class=\"ev-open-count\">2</span>"))
  assert_false(
    contains_str(
      unk_panel, "許可リスト外のキーは未確認件数に含めない。",
    ),
  )
  let rev_panel = match extract_between(header, "ev-open-revisit", "</div>") {
    Some(r) => r
    None => fail("missing ev-open-revisit in header")
  }
  assert_true(
    contains_str(
      rev_panel, "1000 件コーパスでの変換時間を計測する。",
    ),
  )
  // All slot kinds populated in Consequences ledger.
  let ledger = match
    extract_between(body, "<div class=\"ev-ledger\">", "</section>") {
    Some(l) => l
    None => fail("missing ev-ledger in Consequences")
  }
  let gains = match extract_between(ledger, "ev-entry-gain", "ev-entry-loss") {
    Some(s) => s
    None => fail("missing ev-entry-gain")
  }
  assert_true(
    contains_str(gains, "認識的ドリフトのない 4 象限ボード。"),
  )
  let losses = match extract_between(ledger, "ev-entry-loss", "ev-entry-risk") {
    Some(s) => s
    None => fail("missing ev-entry-loss")
  }
  assert_true(
    contains_str(
      losses, "許可リスト外の表記は原文のみに表示される。",
    ),
  )
  let risks = match
    extract_between(ledger, "ev-entry-risk", "ev-entry-unknown") {
    Some(s) => s
    None => fail("missing ev-entry-risk")
  }
  assert_true(
    contains_str(
      risks, "日本語見出しの語彙拡張は新 ADR が必要。",
    ),
  )
  let unknowns = match
    extract_between(ledger, "ev-entry-unknown", "ev-entry-revisit") {
    Some(s) => s
    None => fail("missing ev-entry-unknown")
  }
  assert_true(contains_str(unknowns, "巨大文書でのメモリ上限。"))
  assert_true(contains_str(unknowns, "印刷時の長表折り返し挙動。"))
  assert_true(contains_str(ledger, "ev-entry-revisit"))
  assert_true(
    contains_str(
      ledger, "1000 件コーパスでの変換時間を計測する。",
    ),
  )
  // Bold-lead Losses feeds has_cons_tradeoffs, suppressing uncritical verdict audit notice.
  assert_false(contains_str(body, "ev-audit-notice"))
}

///|
fn realistic_corpus_config() -> String {
  (
    #|preset: adr
    #|id_width: 6
    #|status_values: [proposed, accepted, superseded, withdrawn]
    #|sections: { required: ["Status", "Context", "Decision", "Consequences"], level: 2, ordered: true }
    #|edges: [{ key: depends-on }, { key: supersedes }, { key: amends }]
    #|fields: { title: { required: true }, date: { required: true }, affected_services: { type: list, required: true, min_items: 1 }, tags: { type: list } }
    #|
  )
}

///|
fn realistic_corpus_doc() -> String {
  (
    #|---
    #|title: Migrate session tokens to stateless JWT
    #|date: 2026-06-15
    #|status: accepted
    #|affected_services:
    #|  - auth-gateway
    #|  - session-store
    #|decision-makers:
    #|  - Alice
    #|  - Bob
    #|contacts:
    #|  # primary owners
    #|  - name: Aoi
    #|    role: lead
    #|amends:
    #|  - "000002"
    #|tags:
    #|  - auth
    #|  - security
    #|---
    #|# ADR-000010: Migrate session tokens to stateless JWT
    #|
    #|## Status
    #|
    #|Accepted.
    #|
    #|## Context
    #|
    #|Builds on [[000002|Login flow]] and [[ADR-000003]] (see ![[000004]] and ticket [[PM-2026-009]]).
    #|
    #|## Decision
    #|
    #|Issue short-lived signed tokens at the edge gateway.
    #|
    #|## Consequences
    #|
    #|### Pros
    #|
    #|- Lower lookup latency at the API gateway.
    #|
    #|### Cons / Tradeoffs
    #|
    #|- Token revocation relies on short TTL windows.
    #|
  )
}

///|
test "compile_with_config realistic corpus renders Other frontmatter, lenient refs, and custom edges" {
  let html = match
    @compiler.compile_with_config(
      realistic_corpus_doc(),
      realistic_corpus_config(),
      @ir.RenderOptions::default(),
    ) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(find_duplicate_html_id(html), None)
  assert_false(contains_ci(html, "style="))
  let body = extract_body(html)

  // Labeled, prefixed, !-prefixed, and literal non-ADR refs.
  assert_true(
    contains_str(
      body, "<a class=\"ev-adr-ref\" href=\"#ev-ref-000002\">Login flow</a>",
    ),
  )
  assert_true(
    contains_str(
      body, "<a class=\"ev-adr-ref\" href=\"#ev-ref-000003\">ADR-000003</a>",
    ),
  )
  assert_true(
    contains_str(
      body, "!<a class=\"ev-adr-ref\" href=\"#ev-ref-000004\">000004</a>",
    ),
  )
  assert_true(contains_str(body, "[[PM-2026-009]]"))
  assert_false(contains_str(body, "href=\"#ev-ref-PM-2026-009\""))

  // Exact three related rows: ev-ref-000002, ev-ref-000003, ev-ref-000004.
  let ref_table = match
    extract_between(body, "<table class=\"ev-ref-table\">", "</table>") {
    Some(t) => t
    None => fail("missing ev-ref-table")
  }
  let ref_tbody = match extract_between(ref_table, "<tbody>", "</tbody>") {
    Some(tb) => tb
    None => fail("missing tbody in ev-ref-table")
  }
  assert_eq(count_substr(ref_tbody, "<tr "), 3)
  assert_true(contains_str(ref_tbody, "id=\"ev-ref-000002\""))
  assert_true(contains_str(ref_tbody, "id=\"ev-ref-000003\""))
  assert_true(contains_str(ref_tbody, "id=\"ev-ref-000004\""))

  // Index has Other frontmatter link after Related ADRs.
  let index_nav = match
    extract_between(body, "<nav class=\"ev-index\"", "</nav>") {
    Some(n) => n
    None => fail("missing ev-index nav")
  }
  let rel_idx_pos = find_substr(
    index_nav, "<li><a class=\"ev-index-link\" href=\"#ev-related\">Related ADRs</a></li>",
    0,
  )
  let other_idx_pos = find_substr(
    index_nav, "<li><a class=\"ev-index-link\" href=\"#ev-other-frontmatter\">Other frontmatter</a></li>",
    0,
  )
  assert_true(rel_idx_pos >= 0)
  assert_true(other_idx_pos > rel_idx_pos)

  // Other frontmatter section sits after Related ADRs and before footer.
  let rel_sec_pos = find_substr(body, "id=\"ev-related\"", 0)
  let other_sec_marker = "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">Other frontmatter</h2><ul class=\"ev-list ev-lead-list\">"
  let other_sec_pos = find_substr(body, other_sec_marker, 0)
  let foot_pos = find_substr(body, "<footer class=\"ev-foot\">", 0)
  assert_true(rel_sec_pos >= 0)
  assert_true(other_sec_pos > rel_sec_pos)
  assert_true(foot_pos > other_sec_pos)

  let other_sec = match extract_between(body, other_sec_marker, "</section>") {
    Some(s) => s
    None => fail("missing Other frontmatter section")
  }
  let pos_services = find_substr(
    other_sec, "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>affected_services</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><code class=\"ev-inline-code\">auth-gateway</code>, <code class=\"ev-inline-code\">session-store</code></p></div></li>",
    0,
  )
  let pos_makers = find_substr(
    other_sec, "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>decision-makers</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><code class=\"ev-inline-code\">Alice</code>, <code class=\"ev-inline-code\">Bob</code></p></div></li>",
    0,
  )
  let pos_contacts = find_substr(
    other_sec, "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>contacts</strong></div><div class=\"ev-lead-val\"><pre class=\"ev-code-block\"><code>  - name: Aoi\n    role: lead</code></pre></div></li>",
    0,
  )
  let pos_amends = find_substr(
    other_sec, "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>amends</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><code class=\"ev-inline-code\">000002</code></p></div></li>",
    0,
  )
  assert_true(pos_services >= 0)
  assert_true(pos_makers > pos_services)
  assert_true(pos_contacts > pos_makers)
  assert_true(pos_amends > pos_contacts)
  assert_false(contains_str(other_sec, "<strong>title</strong>"))
  assert_false(contains_str(other_sec, "<strong>date</strong>"))
  assert_false(contains_str(other_sec, "<strong>status</strong>"))
  assert_false(contains_str(other_sec, "<strong>tags</strong>"))
}

///|
test "compile_with_config treats misspelled supercedes key as Other frontmatter without Supersedes header edge" {
  let doc =
    #|---
    #|title: Misspelled edge stays in Other frontmatter
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|supercedes: ["000002"]
    #|---
    #|## Status
    #|Proposed.
    #|
    #|## Context
    #|Ctx.
    #|
    #|## Decision
    #|Dec.
    #|
    #|## Consequences
    #|Cons.
    #|
  let html = match
    @compiler.compile_with_config(
      doc,
      ergoviz_config_yaml(),
      @ir.RenderOptions::default(),
    ) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  let body = extract_body(html)
  let header = match
    extract_between(body, "<header class=\"ev-lineage", "</header>") {
    Some(h) => h
    None => fail("missing ev-lineage header")
  }
  assert_false(contains_str(header, "ev-edge-supersedes"))
  assert_false(contains_str(header, "Supersedes"))

  let other_sec = match
    extract_between(body, "id=\"ev-other-frontmatter\"", "</section>") {
    Some(s) => s
    None => fail("missing Other frontmatter section")
  }
  assert_true(
    contains_str(
      other_sec, "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>supercedes</strong></div><div class=\"ev-lead-val\"><p class=\"ev-paragraph\"><code class=\"ev-inline-code\">000002</code></p></div></li>",
    ),
  )
}

///|
test "compile_with_config fail-closed rejects wrong ref digits, duplicate undeclared key, missing required field, and multiline flow mapping" {
  let cfg =
    #|preset: adr
    #|id_width: 6
    #|sections:
    #|  required: ["Status", "Context", "Decision", "Consequences"]
    #|  level: 2
    #|  ordered: true
    #|fields:
    #|  title:
    #|    required: true
    #|  date:
    #|    required: true
    #|  affected_services:
    #|    type: list
    #|    required: true
    #|    min_items: 1
    #|
  let opts = @ir.RenderOptions::default()

  // 1. Wrong digit count in a reference (5 digits under id_width: 6).
  let wrong_digits_doc =
    #|---
    #|title: Wrong digit count ref
    #|date: 2026-06-15
    #|status: proposed
    #|affected_services: [auth-gateway]
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|See [[12345]] for details.
    #|## Decision
    #|Dec.
    #|## Consequences
    #|Cons.
    #|
  match @compiler.compile_with_config(wrong_digits_doc, cfg, opts) {
    Ok(_) => fail("expected E_INVALID_ADR_REF without HTML")
    Err(diags) => assert_true(has_diag_code(diags, "E_INVALID_ADR_REF"))
  }

  // 2. Duplicate undeclared key in frontmatter.
  let dup_undeclared_doc =
    #|---
    #|title: Duplicate undeclared key
    #|date: 2026-06-15
    #|status: proposed
    #|affected_services: [auth-gateway]
    #|reviewer: Alice
    #|reviewer: Bob
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|Ctx.
    #|## Decision
    #|Dec.
    #|## Consequences
    #|Cons.
    #|
  match @compiler.compile_with_config(dup_undeclared_doc, cfg, opts) {
    Ok(_) => fail("expected E_YAML_DUPLICATE_KEY without HTML")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_DUPLICATE_KEY"))
  }

  // 3. Missing required declared field (affected_services).
  let missing_req_doc =
    #|---
    #|title: Missing required field
    #|date: 2026-06-15
    #|status: proposed
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|Ctx.
    #|## Decision
    #|Dec.
    #|## Consequences
    #|Cons.
    #|
  match @compiler.compile_with_config(missing_req_doc, cfg, opts) {
    Ok(_) => fail("expected E_FM_MISSING_FIELD without HTML")
    Err(diags) => assert_true(has_diag_code(diags, "E_FM_MISSING_FIELD"))
  }

  // 4. Multi-line flow mapping in the config.
  let multiline_flow_cfg =
    #|preset: adr
    #|id_width: 6
    #|sections: {
    #|  level: 2,
    #|  ordered: true
    #|}
    #|
  let minimal_doc =
    #|---
    #|title: Minimal valid doc
    #|date: 2026-06-15
    #|status: proposed
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|Ctx.
    #|## Decision
    #|Dec.
    #|## Consequences
    #|Cons.
    #|
  match @compiler.compile_with_config(minimal_doc, multiline_flow_cfg, opts) {
    Ok(_) => fail("expected E_YAML_UNCLOSED_MAPPING without HTML")
    Err(diags) => assert_true(has_diag_code(diags, "E_YAML_UNCLOSED_MAPPING"))
  }
}

///|
test "compile_with_config without config rejects custom corpus doc with E_FM_UNKNOWN_KEY and E_INVALID_ADR_REF" {
  match
    @compiler.compile_with_config(
      realistic_corpus_doc(),
      "",
      @ir.RenderOptions::default(),
    ) {
    Ok(_) =>
      fail("expected E_FM_UNKNOWN_KEY and E_INVALID_ADR_REF without config")
    Err(diags) => {
      assert_true(has_diag_code(diags, "E_FM_UNKNOWN_KEY"))
      assert_true(has_diag_code(diags, "E_INVALID_ADR_REF"))
    }
  }
}

///|
test "compile_with_config parity with ergoviz_config_yaml for expand_all false and true without Other frontmatter" {
  let src = base_valid_adr()
  let opts_list : Array[@ir.RenderOptions] = [
    @ir.RenderOptions::default(),
    { expand_all: true, },
  ]
  for opts in opts_list {
    let without_cfg = match @compiler.compile_with_config(src, "", opts) {
      Ok(h) => h
      Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
    }
    let with_cfg = match
      @compiler.compile_with_config(src, ergoviz_config_yaml(), opts) {
      Ok(h) => h
      Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
    }
    assert_eq(with_cfg, without_cfg)
    assert_false(contains_str(with_cfg, "ev-other-frontmatter"))
    assert_false(contains_str(with_cfg, "Other frontmatter"))
  }
}

///|
test "compile_with_config escapes </style><script> XSS in extra frontmatter keys, values, and labeled refs" {
  let cfg =
    #|preset: adr
    #|id_width: 6
    #|sections:
    #|  required: ["Status", "Context", "Decision", "Consequences"]
    #|  level: 2
    #|  ordered: true
    #|fields:
    #|  title:
    #|    required: true
    #|  date:
    #|    required: true
    #|  tags:
    #|    type: list
    #|
  let xss_doc =
    #|---
    #|title: XSS escaping under config
    #|date: 2026-06-15
    #|status: proposed
    #|"key</style><script>alert(1)</script>": "val</style><script>alert(2)</script>"
    #|xss_list:
    #|  - "item</style><script>alert(3)</script>"
    #|xss_raw:
    #|  - note: "</style><script>alert(4)</script>"
    #|---
    #|## Status
    #|Proposed.
    #|
    #|## Context
    #|See [[000002|</style><script>alert(5)</script>]].
    #|
    #|## Decision
    #|Escape all user-controlled text.
    #|
    #|## Consequences
    #|No inline script execution.
    #|
  let html = match
    @compiler.compile_with_config(xss_doc, cfg, @ir.RenderOptions::default()) {
    Ok(h) => h
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
  assert_eq(find_duplicate_html_id(html), None)
  assert_false(contains_ci(html, "<script"))
  assert_eq(count_substr(html, "</style>"), 1)
  let body = extract_body(html)
  assert_false(contains_ci(body, "</style>"))
  assert_true(
    contains_str(body, "key&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;"),
  )
  assert_true(
    contains_str(body, "val&lt;/style&gt;&lt;script&gt;alert(2)&lt;/script&gt;"),
  )
  assert_true(
    contains_str(
      body, "item&lt;/style&gt;&lt;script&gt;alert(3)&lt;/script&gt;",
    ),
  )
  assert_true(
    contains_str(body, "&lt;/style&gt;&lt;script&gt;alert(4)&lt;/script&gt;"),
  )
  assert_true(
    contains_str(body, "&lt;/style&gt;&lt;script&gt;alert(5)&lt;/script&gt;"),
  )
}

///|
test "compile_with_config keeps a labelled reference in a bold lead when the label has full-width spaces" {
  let doc =
    #|---
    #|title: Full-width spaces in a label
    #|date: 2026-06-15
    #|status: proposed
    #|affected_components: [compiler]
    #|---
    #|## Status
    #|Proposed.
    #|## Context
    #|- **[[000002|　Core　]]**: details
    #|- **Other**: more
    #|## Decision
    #|Dec.
    #|## Consequences
    #|Cons.
    #|
  match
    @compiler.compile_with_config(
      doc,
      ergoviz_config_yaml(),
      @ir.RenderOptions::default(),
    ) {
    Ok(html) =>
      assert_true(
        contains_str(
          html, "<strong><a class=\"ev-adr-ref\" href=\"#ev-ref-000002\">Core</a></strong>",
        ),
      )
    Err(diags) => fail("unexpected error: " + @ir.diagnostics_to_json(diags))
  }
}
