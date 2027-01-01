///|
/// Single item inside a raw Markdown list, holding inline content and any
/// nested child blocks (sub-lists, tables, code fences, `ev-*` blocks, or
/// continuation paragraphs).
#derive(Eq, Debug)
pub(all) struct RawListItem {
  inlines : Array[@ir.Inline]
  children : Array[RawBlock]
  span : @ir.Span
}

///|
/// Block-level AST node produced by the limited ADR Markdown parser before
/// schema validation and typed `ev-*` parsing.
#derive(Eq, Debug)
pub(all) enum RawBlock {
  Heading(
    level~ : Int32,
    text~ : Array[@ir.Inline],
    raw_text~ : String,
    span~ : @ir.Span,
  )
  Paragraph(inlines~ : Array[@ir.Inline], span~ : @ir.Span)
  BulletList(items~ : Array[RawListItem], span~ : @ir.Span)
  OrderedList(items~ : Array[RawListItem], span~ : @ir.Span)
  CodeBlock(lang~ : String, code~ : String, span~ : @ir.Span)
  EvCompareRaw(body~ : String, content_span~ : @ir.Span, fence_span~ : @ir.Span)
  EvTreeRaw(body~ : String, content_span~ : @ir.Span, fence_span~ : @ir.Span)
  EvFlowRaw(body~ : String, content_span~ : @ir.Span, fence_span~ : @ir.Span)
  EvMetricsRaw(body~ : String, content_span~ : @ir.Span, fence_span~ : @ir.Span)
  Table(
    headers~ : Array[Array[@ir.Inline]],
    rows~ : Array[Array[Array[@ir.Inline]]],
    span~ : @ir.Span,
  )
}

///|
/// Malformed `[[...]]` DocDag wikilink token recorded for Plane 1 validation.
#derive(Eq, Debug)
pub(all) struct InvalidAdrRef {
  raw : String
  span : @ir.Span
}

///|
/// Full result of parsing an ADR Markdown body.
#derive(Eq, Debug)
pub(all) struct ParsedMarkdown {
  blocks : Array[RawBlock]
  adr_refs : Array[String]
  literal_refs : Array[String]
  invalid_adr_refs : Array[InvalidAdrRef]
  unclosed_fence : @ir.Span?
}

///|
fn next_code_point(s : String, idx : Int32) -> (Int32, Int32) {
  let cu = s.code_unit_at(idx).to_int()
  if cu >= 0xd800 && cu <= 0xdbff && idx + 1 < s.length() {
    let lo = s.code_unit_at(idx + 1).to_int()
    if lo >= 0xdc00 && lo <= 0xdfff {
      return (0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00), 2)
    }
  }
  (cu, 1)
}

///|
/// Compares two strings in Unicode scalar lexicographical order rather than
/// MoonBit's shortlex `String::compare`.
fn compare_str_lex(a : String, b : String) -> Int32 {
  let len_a = a.length()
  let len_b = b.length()
  let mut i = 0
  let mut j = 0
  while i < len_a && j < len_b {
    let (cp_a, step_a) = next_code_point(a, i)
    let (cp_b, step_b) = next_code_point(b, j)
    if cp_a != cp_b {
      return cp_a.compare(cp_b)
    }
    i += step_a
    j += step_b
  }
  if i < len_a {
    1
  } else if j < len_b {
    -1
  } else {
    0
  }
}

///|
/// Returns a deduplicated copy of `items` sorted in Unicode scalar
/// lexicographical order.
fn dedup_sort_strings(items : Array[String]) -> Array[String] {
  if items.is_empty() {
    return []
  }
  let sorted = items.copy()
  sorted.sort_by(compare_str_lex)
  let out : Array[String] = []
  for item in sorted {
    if out.is_empty() || out[out.length() - 1] != item {
      out.push(item)
    }
  }
  out
}
