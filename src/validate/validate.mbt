///|
/// Maximum accepted input document size in UTF-16 code units (4 MiB ASCII).
const MAX_INPUT_CODE_UNITS : Int32 = 4_194_304

///|
#derive(Eq)
priv enum SlotKind {
  Pros
  ConsTradeoffs
  Risks
  Unknowns
  RevisitThreshold
}

///|
priv struct SlotBuckets {
  pros : Array[@ir.Block]
  seen_pros : Map[String, Bool]
  cons_tradeoffs : Array[@ir.Block]
  seen_cons_tradeoffs : Map[String, Bool]
  risks : Array[@ir.Block]
  seen_risks : Map[String, Bool]
  unknowns : Array[@ir.Block]
  unknown_items : Array[String]
  seen_unknown_items : Map[String, Bool]
  revisit_thresholds : Array[@ir.Block]
  seen_revisit_thresholds : Map[String, Bool]
}

///|
fn write_inlines_plain_text(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
) -> Unit {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) => buf.write_string(text)
      @ir.Inline::Code(code) => buf.write_string(code)
      @ir.Inline::Strong(children) => write_inlines_plain_text(buf, children)
      @ir.Inline::Emphasis(children) => write_inlines_plain_text(buf, children)
      @ir.Inline::Link(text~, url~) => {
        ignore(url)
        write_inlines_plain_text(buf, text)
      }
      @ir.Inline::AdrRef(id) => {
        buf.write_string("[[")
        buf.write_string(id)
        buf.write_string("]]")
      }
    }
  }
}

///|
fn inlines_to_plain_text(inlines : Array[@ir.Inline]) -> String {
  let buf = StringBuilder()
  write_inlines_plain_text(buf, inlines)
  buf.to_string()
}

///|
fn is_placeholder_text(raw : String) -> Bool {
  let t = trim_ws(raw)
  if t.is_empty() || t == "-" || t == "なし" {
    return true
  }
  let lower = ascii_lower(t)
  lower == "none" || lower == "n/a"
}

///|
fn table_row_meaningful_text(cells : Array[Array[@ir.Inline]]) -> String? {
  let mut has_meaningful = false
  let buf = StringBuilder()
  for cell in cells {
    let text = trim_ws(inlines_to_plain_text(cell))
    if !is_placeholder_text(text) {
      has_meaningful = true
    }
    if !text.is_empty() {
      if !buf.is_empty() {
        buf.write_string(" | ")
      }
      buf.write_string(text)
    }
  }
  if has_meaningful {
    Some(buf.to_string())
  } else {
    None
  }
}

///|
fn block_has_meaningful_content(block : @ir.Block) -> Bool {
  match block {
    @ir.Block::Heading(..) => false
    @ir.Block::Paragraph(inlines) =>
      !is_placeholder_text(inlines_to_plain_text(inlines))
    @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) => {
      for item in items {
        if !is_placeholder_text(inlines_to_plain_text(item.inlines)) {
          return true
        }
        for child in item.children {
          if block_has_meaningful_content(child) {
            return true
          }
        }
      }
      false
    }
    @ir.Block::CodeBlock(code~, ..) => !is_placeholder_text(code)
    @ir.Block::Table(headers~, rows~) =>
      if !rows.is_empty() {
        for row in rows {
          if table_row_meaningful_text(row) is Some(_) {
            return true
          }
        }
        false
      } else {
        table_row_meaningful_text(headers) is Some(_)
      }
    @ir.Block::Compare(_)
    | @ir.Block::Tree(_)
    | @ir.Block::Flow(_)
    | @ir.Block::Metrics(_) => true
  }
}

///|
fn record_unique_slot_text(
  text : String,
  seen : Map[String, Bool],
  items_out : Array[String]?,
) -> Bool {
  if is_placeholder_text(text) || seen.contains(text) {
    return false
  }
  seen[text] = true
  match items_out {
    Some(list) => list.push(text)
    None => ()
  }
  true
}

///|
fn filter_slot_list_items(
  items : Array[@ir.ListItem],
  seen : Map[String, Bool],
  items_out : Array[String]?,
) -> Array[@ir.ListItem] {
  let out : Array[@ir.ListItem] = []
  for item in items {
    let text = trim_ws(inlines_to_plain_text(item.inlines))
    let is_fresh = record_unique_slot_text(text, seen, items_out)
    let filtered_children : Array[@ir.Block] = []
    for child in item.children {
      match filter_slot_block(child, seen, items_out) {
        Some(f_child) => filtered_children.push(f_child)
        None => ()
      }
    }
    if is_fresh || !filtered_children.is_empty() {
      out.push({ inlines: item.inlines, children: filtered_children, })
    }
  }
  out
}

///|
fn filter_slot_block(
  block : @ir.Block,
  seen : Map[String, Bool],
  items_out : Array[String]?,
) -> @ir.Block? {
  match block {
    @ir.Block::Heading(..) => None
    @ir.Block::Paragraph(inlines) => {
      let text = trim_ws(inlines_to_plain_text(inlines))
      if record_unique_slot_text(text, seen, items_out) {
        Some(block)
      } else {
        None
      }
    }
    @ir.Block::BulletList(items) => {
      let filtered = filter_slot_list_items(items, seen, items_out)
      if filtered.is_empty() {
        None
      } else {
        Some(@ir.Block::BulletList(filtered))
      }
    }
    @ir.Block::OrderedList(items) => {
      let filtered = filter_slot_list_items(items, seen, items_out)
      if filtered.is_empty() {
        None
      } else {
        Some(@ir.Block::OrderedList(filtered))
      }
    }
    @ir.Block::CodeBlock(code~, ..) => {
      let text = trim_ws(code)
      if record_unique_slot_text(text, seen, items_out) {
        Some(block)
      } else {
        None
      }
    }
    @ir.Block::Table(headers~, rows~) =>
      if !rows.is_empty() {
        let filtered_rows : Array[Array[Array[@ir.Inline]]] = []
        for row in rows {
          match table_row_meaningful_text(row) {
            Some(summary) =>
              if record_unique_slot_text(summary, seen, items_out) {
                filtered_rows.push(row)
              }
            None => ()
          }
        }
        if filtered_rows.is_empty() {
          None
        } else {
          Some(@ir.Block::Table(headers~, rows=filtered_rows))
        }
      } else {
        match table_row_meaningful_text(headers) {
          Some(summary) =>
            if record_unique_slot_text(summary, seen, items_out) {
              Some(block)
            } else {
              None
            }
          None => None
        }
      }
    @ir.Block::Compare(cb) => {
      if items_out is Some(_) {
        ignore(
          record_unique_slot_text(
            "Decision comparison: " + cb.verdict,
            seen,
            items_out,
          ),
        )
      }
      Some(block)
    }
    @ir.Block::Tree(tb) => {
      if items_out is Some(_) {
        ignore(record_unique_slot_text(tb.title, seen, items_out))
      }
      Some(block)
    }
    @ir.Block::Flow(fb) => {
      if items_out is Some(_) {
        ignore(record_unique_slot_text(fb.title, seen, items_out))
      }
      Some(block)
    }
    @ir.Block::Metrics(mb) => {
      if items_out is Some(_) {
        ignore(record_unique_slot_text(mb.title, seen, items_out))
      }
      Some(block)
    }
  }
}

///|
fn raw_block_span(raw_block : @markdown.RawBlock) -> @ir.Span {
  match raw_block {
    @markdown.RawBlock::Heading(span~, ..)
    | @markdown.RawBlock::Paragraph(span~, ..)
    | @markdown.RawBlock::BulletList(span~, ..)
    | @markdown.RawBlock::OrderedList(span~, ..)
    | @markdown.RawBlock::CodeBlock(span~, ..)
    | @markdown.RawBlock::Table(span~, ..) => span
    @markdown.RawBlock::EvCompareRaw(fence_span~, ..)
    | @markdown.RawBlock::EvTreeRaw(fence_span~, ..)
    | @markdown.RawBlock::EvFlowRaw(fence_span~, ..)
    | @markdown.RawBlock::EvMetricsRaw(fence_span~, ..) => fence_span
  }
}

///|
fn convert_raw_list_items(
  raw_items : Array[@markdown.RawListItem],
  unclosed_fence : @ir.Span?,
  compares : Array[@ir.CompareBlock],
  trees : Array[@ir.TreeBlock],
  flows : Array[@ir.FlowBlock],
  metrics : Array[@ir.MetricsBlock],
  diags : Array[@ir.Diagnostic],
) -> Array[@ir.ListItem] {
  let out : Array[@ir.ListItem] = []
  for item in raw_items {
    let children : Array[@ir.Block] = []
    for child in item.children {
      match
        convert_raw_block(
          child, unclosed_fence, compares, trees, flows, metrics, diags,
        ) {
        Some(blk) => children.push(blk)
        None => ()
      }
    }
    out.push({ inlines: item.inlines, children, })
  }
  out
}

///|
fn convert_raw_block(
  raw_block : @markdown.RawBlock,
  unclosed_fence : @ir.Span?,
  compares : Array[@ir.CompareBlock],
  trees : Array[@ir.TreeBlock],
  flows : Array[@ir.FlowBlock],
  metrics : Array[@ir.MetricsBlock],
  diags : Array[@ir.Diagnostic],
) -> @ir.Block? {
  match raw_block {
    @markdown.RawBlock::Heading(level~, text~, raw_text~, ..) =>
      Some(@ir.Block::Heading(level~, text~, raw_text~))
    @markdown.RawBlock::Paragraph(inlines~, ..) =>
      Some(@ir.Block::Paragraph(inlines))
    @markdown.RawBlock::BulletList(items~, ..) =>
      Some(
        @ir.Block::BulletList(
          convert_raw_list_items(
            items, unclosed_fence, compares, trees, flows, metrics, diags,
          ),
        ),
      )
    @markdown.RawBlock::OrderedList(items~, ..) =>
      Some(
        @ir.Block::OrderedList(
          convert_raw_list_items(
            items, unclosed_fence, compares, trees, flows, metrics, diags,
          ),
        ),
      )
    @markdown.RawBlock::CodeBlock(lang~, code~, ..) =>
      Some(@ir.Block::CodeBlock(lang~, code~))
    @markdown.RawBlock::Table(headers~, rows~, ..) =>
      Some(@ir.Block::Table(headers~, rows~))
    @markdown.RawBlock::EvCompareRaw(body~, content_span~, fence_span~) =>
      if unclosed_fence == Some(fence_span) {
        None
      } else {
        match validate_compare(body, content_span, fence_span, diags) {
          Some(cb) => {
            compares.push(cb)
            Some(@ir.Block::Compare(cb))
          }
          None => None
        }
      }
    @markdown.RawBlock::EvTreeRaw(body~, content_span~, fence_span~) =>
      if unclosed_fence == Some(fence_span) {
        None
      } else {
        match validate_tree(body, content_span, fence_span, diags) {
          Some(tb) => {
            trees.push(tb)
            Some(@ir.Block::Tree(tb))
          }
          None => None
        }
      }
    @markdown.RawBlock::EvFlowRaw(body~, content_span~, fence_span~) =>
      if unclosed_fence == Some(fence_span) {
        None
      } else {
        match validate_flow(body, content_span, fence_span, diags) {
          Some(fb) => {
            flows.push(fb)
            Some(@ir.Block::Flow(fb))
          }
          None => None
        }
      }
    @markdown.RawBlock::EvMetricsRaw(body~, content_span~, fence_span~) =>
      if unclosed_fence == Some(fence_span) {
        None
      } else {
        match validate_metrics(body, content_span, fence_span, diags) {
          Some(mb) => {
            metrics.push(mb)
            Some(@ir.Block::Metrics(mb))
          }
          None => None
        }
      }
  }
}

///|
fn classify_section_kind(raw_text : String) -> @ir.SectionKind {
  match raw_text {
    "Status" | "ステータス" => @ir.SectionKind::Status
    "Context" | "コンテキスト" => @ir.SectionKind::Context
    "Decision" | "決定" => @ir.SectionKind::Decision
    "Consequences" | "影響とトレードオフ" | "帰結" =>
      @ir.SectionKind::Consequences
    "Evidence"
    | "Benchmarks"
    | "根拠"
    | "根拠（調査結果・出典）" => @ir.SectionKind::Evidence
    "Alternatives"
    | "Considered Alternatives"
    | "Alternatives Considered"
    | "Options Considered"
    | "検討した代替案"
    | "代替案と棄却理由" => @ir.SectionKind::Alternatives
    "Related ADRs" | "Related Decisions" | "関連ADR" | "関連 ADR" =>
      @ir.SectionKind::Related
    _ => @ir.SectionKind::Other(raw_text)
  }
}

///|
fn format_section_alts_limited(
  alts : Array[String],
  max_code_units : Int32,
) -> (String, Bool) {
  let mut total : Int32 = 0
  let mut fits = true
  for i, alt in alts {
    let step = (if i > 0 { 1 } else { 0 }) + alt.length()
    if total + step > max_code_units {
      fits = false
      break
    }
    total += step
  }
  if fits {
    let buf = StringBuilder()
    for i, alt in alts {
      if i > 0 {
        buf.write_char('|')
      }
      buf.write_string(alt)
    }
    return (buf.to_string(), false)
  }
  let budget = max_code_units - 3
  let buf = StringBuilder()
  let mut used : Int32 = 0
  for i, alt in alts {
    let sep_len = if i > 0 { 1 } else { 0 }
    if used + sep_len + alt.length() <= budget {
      if i > 0 {
        buf.write_char('|')
      }
      buf.write_string(alt)
      used += sep_len + alt.length()
    } else {
      let rem = budget - used - sep_len
      if rem > 0 {
        if i > 0 {
          buf.write_char('|')
        }
        buf.write_string(truncate_utf16_prefix(alt, rem))
      }
      break
    }
  }
  buf.write_string("...")
  (buf.to_string(), true)
}

///|
fn format_section_alts(alts : Array[String]) -> String {
  let (formatted, _) = format_section_alts_limited(
    alts,
    MAX_DIAG_SUMMARY_CODE_UNITS,
  )
  formatted
}

///|
fn format_required_order(required_sections : Array[Array[String]]) -> String {
  let count = required_sections.length()
  let preview_limit = if count <= MAX_DIAG_SUMMARY_ITEMS {
    count
  } else {
    MAX_DIAG_SUMMARY_ITEMS
  }
  let items : Array[String] = []
  let mut any_alt_truncated = false
  for i = 0; i < preview_limit; i = i + 1 {
    let (alt_str, truncated) = format_section_alts_limited(
      required_sections[i],
      MAX_DIAG_SUMMARY_CODE_UNITS,
    )
    if truncated {
      any_alt_truncated = true
    }
    items.push(alt_str)
  }
  if count <= MAX_DIAG_SUMMARY_ITEMS && !any_alt_truncated {
    return format_bounded_summary(items, " -> ", " -> ...")
  }
  let suffix = " -> ..."
  let budget = MAX_DIAG_SUMMARY_CODE_UNITS - suffix.length()
  let buf = StringBuilder()
  let mut used : Int32 = 0
  for i, item in items {
    let sep_len = if i > 0 { 4 } else { 0 }
    if used + sep_len + item.length() > budget {
      if i == 0 {
        buf.write_string(
          truncate_utf16_prefix(item, MAX_DIAG_SUMMARY_CODE_UNITS - 3),
        )
        buf.write_string("...")
        return buf.to_string()
      }
      break
    }
    if i > 0 {
      buf.write_string(" -> ")
    }
    buf.write_string(item)
    used += sep_len + item.length()
  }
  buf.write_string(suffix)
  buf.to_string()
}

///|
fn validate_corpus_schema(
  schema : @ir.CorpusSchema,
  diags : Array[@ir.Diagnostic],
) -> Unit {
  if schema.id_width < 1 || schema.id_width > 12 {
    push_plane1(
      diags,
      "E_CONFIG_INVALID",
      1,
      1,
      "Schema 'id_width' must be an integer between 1 and 12 (got \{schema.id_width})",
    )
  }
  if schema.section_level < 1 || schema.section_level > 6 {
    push_plane1(
      diags,
      "E_CONFIG_INVALID",
      1,
      1,
      "Schema 'section_level' must be an integer between 1 and 6 (got \{schema.section_level})",
    )
  }
  if schema.status_values.is_empty() {
    push_plane1(
      diags, "E_CONFIG_INVALID", 1, 1, "Schema 'status_values' must be non-empty",
    )
  }
  let field_names : Map[String, Bool] = Map([])
  for spec in schema.field_specs {
    field_names[spec.name] = true
  }
  for edge_key in schema.edge_keys {
    if edge_key == "title" || edge_key == "date" || edge_key == "status" {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        1,
        1,
        "Reserved core frontmatter key '\{edge_key}' cannot be declared in schema 'edge_keys'",
      )
    } else if field_names.contains(edge_key) {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        1,
        1,
        "Frontmatter key '\{edge_key}' cannot be declared in both 'field_specs' and 'edge_keys'",
      )
    }
  }
}

///|
fn heading_hashes(level : Int32) -> String {
  let buf = StringBuilder()
  for _ in 0..<level {
    buf.write_char('#')
  }
  buf.to_string()
}

///|
fn sample_adr_id(width : Int32) -> String {
  let buf = StringBuilder()
  for _ in 1..<width {
    buf.write_char('0')
  }
  buf.write_char('1')
  buf.to_string()
}

///|
fn is_slot_trailing_punct(ch : Char) -> Bool {
  ch == '。' || ch == '：' || ch == ':' || ch == '.'
}

///|
fn is_slot_prefix_boundary(ch : Char) -> Bool {
  ch == '・' ||
  ch == 'と' ||
  ch == '、' ||
  ch == '／' ||
  ch == '/' ||
  ch == '（' ||
  ch == '(' ||
  ch == ' '
}

///|
let slot_allowlist : Array[(String, SlotKind)] = [
  ("Unknowns", SlotKind::Unknowns),
  ("Unverified", SlotKind::Unknowns),
  ("Open Questions", SlotKind::Unknowns),
  ("未確認", SlotKind::Unknowns),
  ("未確認事項", SlotKind::Unknowns),
  ("確かめていないこと", SlotKind::Unknowns),
  ("未決事項", SlotKind::Unknowns),
  ("確かめていない範囲", SlotKind::Unknowns),
  ("Revisit Threshold", SlotKind::RevisitThreshold),
  ("Verification Gates", SlotKind::RevisitThreshold),
  ("決定を覆す条件", SlotKind::RevisitThreshold),
  ("決定を覆す条件（Threshold）", SlotKind::RevisitThreshold),
  ("今後の検証ゲート", SlotKind::RevisitThreshold),
  ("見直し条件", SlotKind::RevisitThreshold),
  ("Pros", SlotKind::Pros),
  ("Gains", SlotKind::Pros),
  ("Benefits", SlotKind::Pros),
  ("得るもの", SlotKind::Pros),
  ("メリット", SlotKind::Pros),
  ("利点", SlotKind::Pros),
  ("Cons", SlotKind::ConsTradeoffs),
  ("Cons / Tradeoffs", SlotKind::ConsTradeoffs),
  ("Tradeoffs", SlotKind::ConsTradeoffs),
  ("Losses", SlotKind::ConsTradeoffs),
  ("失うもの", SlotKind::ConsTradeoffs),
  ("デメリット", SlotKind::ConsTradeoffs),
  ("トレードオフ", SlotKind::ConsTradeoffs),
  ("Risks", SlotKind::Risks),
  ("Accepted Risks", SlotKind::Risks),
  ("引き受けるリスク", SlotKind::Risks),
  ("リスク", SlotKind::Risks),
]

///|
fn strip_trailing_single_punct(raw : String) -> String {
  let trimmed = trim_ws(raw)
  let chars : Array[Char] = []
  for ch in trimmed {
    chars.push(ch)
  }
  let len = chars.length()
  if len > 0 && is_slot_trailing_punct(chars[len - 1]) {
    let buf = StringBuilder()
    for i = 0; i < len - 1; i = i + 1 {
      buf.write_char(chars[i])
    }
    trim_ws(buf.to_string())
  } else {
    trimmed
  }
}

///|
fn trim_leading_ws(s : String) -> String {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  let len = chars.length()
  let mut start = 0
  while start < len && is_ws(chars[start]) {
    start += 1
  }
  if start == 0 {
    return s
  }
  let buf = StringBuilder()
  let mut i = start
  while i < len {
    buf.write_char(chars[i])
    i += 1
  }
  buf.to_string()
}

///|
/// Matches `key_chars` against `term` using exact or boundary-delimited prefix
/// matching, returning the matched scalar count so callers can pick the longest
/// matching allowlist term.
fn match_slot_term_len(key_chars : Array[Char], term : String) -> Int32? {
  let klen = key_chars.length()
  let mut i = 0
  for ch in term {
    if i >= klen || key_chars[i] != ch {
      return None
    }
    i += 1
  }
  if i == klen || is_slot_prefix_boundary(key_chars[i]) {
    Some(i)
  } else {
    None
  }
}

///|
fn classify_slot_key(raw_key : String) -> SlotKind? {
  let trimmed = trim_ws(raw_key)
  if trimmed.is_empty() {
    return None
  }
  let key_chars : Array[Char] = []
  for ch in trimmed {
    key_chars.push(ch)
  }
  let mut best_len = 0
  let mut best_kind : SlotKind? = None
  for entry in slot_allowlist {
    let (term, kind) = entry
    match match_slot_term_len(key_chars, term) {
      Some(matched_len) =>
        if matched_len > best_len {
          best_len = matched_len
          best_kind = Some(kind)
        }
      None => ()
    }
  }
  best_kind
}

///|
fn classify_slot_heading(raw_text : String) -> SlotKind? {
  classify_slot_key(strip_trailing_single_punct(raw_text))
}

///|
fn ends_with_slot_punct(raw : String) -> Bool {
  let trimmed = trim_ws(raw)
  let mut last : Char? = None
  for ch in trimmed {
    last = Some(ch)
  }
  match last {
    Some(ch) => is_slot_trailing_punct(ch)
    None => false
  }
}

///|
fn strip_required_single_trailing_punct(raw : String) -> String? {
  let trimmed = trim_ws(raw)
  let chars : Array[Char] = []
  for ch in trimmed {
    chars.push(ch)
  }
  let len = chars.length()
  if len < 2 || !is_slot_trailing_punct(chars[len - 1]) {
    return None
  }
  let mut end = len - 1
  while end > 0 && is_ws(chars[end - 1]) {
    end -= 1
  }
  if end == 0 || is_slot_trailing_punct(chars[end - 1]) {
    return None
  }
  let buf = StringBuilder()
  for i = 0; i < end; i = i + 1 {
    buf.write_char(chars[i])
  }
  Some(buf.to_string())
}

///|
/// Strips a single leading slot delimiter immediately after `Inline::Strong`,
/// rejecting doubled delimiters (e.g. `::`, `：：`).
fn strip_required_single_leading_punct(raw : String) -> String? {
  let chars : Array[Char] = []
  for ch in raw {
    chars.push(ch)
  }
  let len = chars.length()
  if len == 0 || !is_slot_trailing_punct(chars[0]) {
    return None
  }
  if len >= 2 && is_slot_trailing_punct(chars[1]) {
    return None
  }
  let buf = StringBuilder()
  for i = 1; i < len; i = i + 1 {
    buf.write_char(chars[i])
  }
  Some(buf.to_string())
}

///|
fn has_only_whitespace_inlines(
  inlines : Array[@ir.Inline],
  start_idx : Int32,
) -> Bool {
  let len = inlines.length()
  let mut i = start_idx
  while i < len {
    match inlines[i] {
      @ir.Inline::Text(text) if trim_ws(text).is_empty() => i += 1
      _ => return false
    }
  }
  true
}

///|
fn collect_remaining_inlines(
  inlines : Array[@ir.Inline],
  start_idx : Int32,
  leading_text : String?,
) -> Array[@ir.Inline] {
  let remaining : Array[@ir.Inline] = []
  let mut trimmed_first = false
  match leading_text {
    Some(text) => {
      let t = trim_leading_ws(text)
      if !t.is_empty() {
        remaining.push(@ir.Inline::Text(t))
        trimmed_first = true
      }
    }
    None => ()
  }
  let len = inlines.length()
  let mut i = start_idx
  while i < len {
    let item = inlines[i]
    if !trimmed_first {
      match item {
        @ir.Inline::Text(text) => {
          let t = trim_leading_ws(text)
          if !t.is_empty() {
            remaining.push(@ir.Inline::Text(t))
            trimmed_first = true
          }
        }
        _ => {
          remaining.push(item)
          trimmed_first = true
        }
      }
    } else {
      remaining.push(item)
    }
    i += 1
  }
  remaining
}

///|
/// Extracts a leading `Inline::Strong` slot key using the three accepted forms:
/// delimiter-inside, delimiter-outside, or bare strong with child blocks.
fn split_leading_bold_key(
  inlines : Array[@ir.Inline],
  has_children : Bool,
) -> (String, Array[@ir.Inline])? {
  let len = inlines.length()
  let mut idx = 0
  while idx < len {
    match inlines[idx] {
      @ir.Inline::Text(text) if trim_ws(text).is_empty() => idx += 1
      _ => break
    }
  }
  if idx >= len {
    return None
  }
  let children = match inlines[idx] {
    @ir.Inline::Strong(c) => c
    _ => return None
  }
  let raw_strong = inlines_to_plain_text(children)
  match strip_required_single_trailing_punct(raw_strong) {
    Some(key) =>
      return Some((key, collect_remaining_inlines(inlines, idx + 1, None)))
    None => ()
  }
  let trimmed_strong = trim_ws(raw_strong)
  if trimmed_strong.is_empty() || ends_with_slot_punct(trimmed_strong) {
    return None
  }
  if idx + 1 < len {
    match inlines[idx + 1] {
      @ir.Inline::Text(text) =>
        match strip_required_single_leading_punct(text) {
          Some(after_delim) =>
            return Some(
              (
                trimmed_strong,
                collect_remaining_inlines(inlines, idx + 2, Some(after_delim)),
              ),
            )
          None => ()
        }
      _ => ()
    }
  }
  if has_children && has_only_whitespace_inlines(inlines, idx + 1) {
    return Some((trimmed_strong, []))
  }
  None
}

///|
fn route_slot_block(
  slot : SlotKind,
  blk : @ir.Block,
  slots : SlotBuckets,
) -> Unit {
  match slot {
    SlotKind::Pros =>
      match filter_slot_block(blk, slots.seen_pros, None) {
        Some(filtered) => slots.pros.push(filtered)
        None => ()
      }
    SlotKind::ConsTradeoffs =>
      match filter_slot_block(blk, slots.seen_cons_tradeoffs, None) {
        Some(filtered) => slots.cons_tradeoffs.push(filtered)
        None => ()
      }
    SlotKind::Risks =>
      match filter_slot_block(blk, slots.seen_risks, None) {
        Some(filtered) => slots.risks.push(filtered)
        None => ()
      }
    SlotKind::Unknowns =>
      match
        filter_slot_block(
          blk,
          slots.seen_unknown_items,
          Some(slots.unknown_items),
        ) {
        Some(filtered) => slots.unknowns.push(filtered)
        None => ()
      }
    SlotKind::RevisitThreshold =>
      match filter_slot_block(blk, slots.seen_revisit_thresholds, None) {
        Some(filtered) => slots.revisit_thresholds.push(filtered)
        None => ()
      }
  }
}

///|
fn extract_bold_lead_slots(
  items : Array[@ir.ListItem],
  unknowns_only : Bool,
  slots : SlotBuckets,
) -> Unit {
  for item in items {
    match split_leading_bold_key(item.inlines, !item.children.is_empty()) {
      None => ()
      Some((key, remaining)) =>
        match classify_slot_key(key) {
          None => ()
          Some(slot) => {
            if unknowns_only && slot != SlotKind::Unknowns {
              continue
            }
            if !is_placeholder_text(inlines_to_plain_text(remaining)) {
              route_slot_block(slot, @ir.Block::Paragraph(remaining), slots)
            }
            for child in item.children {
              route_slot_block(slot, child, slots)
            }
          }
        }
    }
  }
}

///|
fn compute_audit(
  compares : Array[@ir.CompareBlock],
  cons_tradeoffs : Array[@ir.Block],
) -> @ir.AuditSummary {
  let mut has_cons_tradeoffs = false
  for block in cons_tradeoffs {
    if block_has_meaningful_content(block) {
      has_cons_tradeoffs = true
      break
    }
  }

  let weak_cells : Array[@ir.WeakCellSignal] = []
  let uncritical_verdicts : Array[@ir.UncriticalVerdictSignal] = []
  let mut unknown_cell_count : Int32 = 0

  for ci, cb in compares {
    let mut all_verdict_high = !cb.criteria.is_empty()
    for ri, crit in cb.criteria {
      for rating in crit.ratings {
        if rating == @ir.CompareRating::Unknown {
          unknown_cell_count += 1
        }
      }
      if cb.verdict_index < 0 || cb.verdict_index >= crit.ratings.length() {
        all_verdict_high = false
        continue
      }
      let verdict_rating = crit.ratings[cb.verdict_index]
      if verdict_rating.rank() != Some(3) {
        all_verdict_high = false
      }
      match verdict_rating {
        @ir.CompareRating::Unknown =>
          weak_cells.push({
            compare_index: ci,
            criterion_index: ri,
            criterion_name: crit.name,
            verdict_rating,
            reason: "unknown_rating",
          })
        @ir.CompareRating::Low(_) =>
          weak_cells.push({
            compare_index: ci,
            criterion_index: ri,
            criterion_name: crit.name,
            verdict_rating,
            reason: "low_rating",
          })
        _ =>
          match verdict_rating.rank() {
            Some(v_rank) => {
              let mut beaten = false
              for oi, other in crit.ratings {
                if oi != cb.verdict_index {
                  match other.rank() {
                    Some(o_rank) =>
                      if o_rank > v_rank {
                        beaten = true
                        break
                      }
                    None => ()
                  }
                }
              }
              if beaten {
                weak_cells.push({
                  compare_index: ci,
                  criterion_index: ri,
                  criterion_name: crit.name,
                  verdict_rating,
                  reason: "lower_than_alternative",
                })
              }
            }
            None => ()
          }
      }
    }
    if all_verdict_high && !has_cons_tradeoffs {
      let verdict_label = if cb.verdict_index >= 0 &&
        cb.verdict_index < cb.options.length() {
        cb.options[cb.verdict_index].label
      } else {
        cb.verdict
      }
      uncritical_verdicts.push({
        compare_index: ci,
        verdict_key: cb.verdict,
        verdict_label,
      })
    }
  }

  { weak_cells, uncritical_verdicts, unknown_cell_count, has_cons_tradeoffs, }
}

///|
/// Parses and validates a single DocDag ADR document against an explicit
/// `CorpusSchema` under the Two-Plane Contract (Plane 1 fail-closed,
/// Plane 2 fail-open).
pub fn parse_and_validate_with_schema(
  source : String,
  schema : @ir.CorpusSchema,
) -> Result[@ir.DocumentIR, Array[@ir.Diagnostic]] {
  if source.length() > MAX_INPUT_CODE_UNITS {
    return Err([
      @ir.Diagnostic::new(
        "E_INPUT_TOO_LARGE",
        @ir.Plane::Plane1,
        1,
        1,
        "Input exceeds maximum allowed size of \{MAX_INPUT_CODE_UNITS} code units (got \{source.length()})",
      ),
    ])
  }
  let schema_diags : Array[@ir.Diagnostic] = []
  validate_corpus_schema(schema, schema_diags)
  if !schema_diags.is_empty() {
    return Err(@ir.sort_diagnostics(schema_diags))
  }
  let id_width = effective_id_width(schema.id_width)
  let sec_level = schema.section_level
  let sec_hashes = heading_hashes(sec_level)
  let slot_level = sec_level + 1
  let lines = split_document_lines(source)
  let total_lines = lines.length()
  let diags : Array[@ir.Diagnostic] = []

  let (fm_opt, body, body_start_line) = match
    extract_frontmatter(lines, diags) {
    FrontmatterExtract::Unclosed => return Err(@ir.sort_diagnostics(diags))
    FrontmatterExtract::Missing(body~, body_start_line~) =>
      (None, body, body_start_line)
    FrontmatterExtract::Empty(body~, body_start_line~) =>
      (None, body, body_start_line)
    FrontmatterExtract::Found(fm_text~, body~, body_start_line~) =>
      (validate_frontmatter(fm_text, schema, diags), body, body_start_line)
  }

  let parsed = @markdown.parse_markdown(
    body,
    base_line=body_start_line,
    id_width~,
  )
  match parsed.unclosed_fence {
    Some(span) =>
      push_plane1(
        diags,
        "E_MD_UNCLOSED_FENCE",
        span.line,
        span.col,
        "Unclosed fenced code block",
      )
    None => ()
  }
  let sample_id = sample_adr_id(id_width)
  for inv in parsed.invalid_adr_refs {
    push_plane1(
      diags,
      "E_INVALID_ADR_REF",
      inv.span.line,
      inv.span.col,
      "Invalid ADR reference '\{inv.raw}': expected \{id_width}-digit zero-padded ID such as [[\{sample_id}]]",
    )
  }

  let mut doc_title_h1 : String? = None
  let sections : Array[@ir.Section] = []
  let compares : Array[@ir.CompareBlock] = []
  let trees : Array[@ir.TreeBlock] = []
  let flows : Array[@ir.FlowBlock] = []
  let metrics : Array[@ir.MetricsBlock] = []
  let slots : SlotBuckets = {
    pros: [],
    seen_pros: Map([]),
    cons_tradeoffs: [],
    seen_cons_tradeoffs: Map([]),
    risks: [],
    seen_risks: Map([]),
    unknowns: [],
    unknown_items: [],
    seen_unknown_items: Map([]),
    revisit_thresholds: [],
    seen_revisit_thresholds: Map([]),
  }

  let req_count = schema.required_sections.length()
  let required_section_index : Map[String, Int32] = Map([])
  for ord, alts in schema.required_sections {
    for alt in alts {
      if !required_section_index.contains(alt) {
        required_section_index[alt] = ord
      }
    }
  }
  let seen_required : Array[Bool] = Array::make(req_count, false)
  let mut max_required_seen : Int32 = -1
  let expected_order = format_required_order(schema.required_sections)
  let mut active_slot : SlotKind? = None

  for raw_block in parsed.blocks {
    match raw_block {
      @markdown.RawBlock::Heading(level~, text~, raw_text~, span~) =>
        if level == sec_level {
          let kind = classify_section_kind(raw_text)
          let ord = match required_section_index.get(raw_text) {
            Some(o) => o
            None => -1
          }
          if ord >= 0 {
            if seen_required[ord] {
              push_plane1(
                diags,
                "E_SECTION_DUPLICATE",
                span.line,
                span.col,
                "Duplicate required H\{sec_level} section '\{sec_hashes} \{raw_text}'",
              )
            } else {
              if schema.sections_ordered && ord < max_required_seen {
                push_plane1(
                  diags,
                  "E_SECTION_ORDER",
                  span.line,
                  span.col,
                  "Required H\{sec_level} section '\{sec_hashes} \{raw_text}' is out of order (expected \{expected_order})",
                )
              } else if ord > max_required_seen {
                max_required_seen = ord
              }
              seen_required[ord] = true
            }
          }
          sections.push({ kind, heading: raw_text, blocks: [], })
          active_slot = None
        } else if sections.is_empty() {
          if level == 1 && doc_title_h1 is None {
            doc_title_h1 = Some(raw_text)
          } else {
            let msg = if level == 1 {
              "Duplicate H1 heading before the first '\{sec_hashes}' section"
            } else {
              "Unexpected heading before the first '\{sec_hashes}' section"
            }
            push_plane1(
              diags,
              "E_CONTENT_BEFORE_SECTION",
              span.line,
              span.col,
              msg,
            )
          }
        } else {
          let cur_sec = sections[sections.length() - 1]
          let blk = @ir.Block::Heading(level~, text~, raw_text~)
          cur_sec.blocks.push(blk)
          if cur_sec.kind == @ir.SectionKind::Consequences {
            if level == slot_level {
              active_slot = classify_slot_heading(raw_text)
            } else if level < slot_level {
              active_slot = None
            } else {
              match active_slot {
                Some(SlotKind::Unknowns) => ()
                Some(SlotKind::RevisitThreshold) =>
                  slots.revisit_thresholds.push(blk)
                Some(SlotKind::Pros) => slots.pros.push(blk)
                Some(SlotKind::ConsTradeoffs) => slots.cons_tradeoffs.push(blk)
                Some(SlotKind::Risks) => slots.risks.push(blk)
                None => ()
              }
            }
          }
        }
      _ => {
        if sections.is_empty() {
          let blk_span = raw_block_span(raw_block)
          push_plane1(
            diags,
            "E_CONTENT_BEFORE_SECTION",
            blk_span.line,
            blk_span.col,
            "Unexpected content before the first '\{sec_hashes}' section",
          )
        }
        let converted = convert_raw_block(
          raw_block,
          parsed.unclosed_fence,
          compares,
          trees,
          flows,
          metrics,
          diags,
        )
        match converted {
          Some(blk) =>
            if !sections.is_empty() {
              let cur_sec = sections[sections.length() - 1]
              cur_sec.blocks.push(blk)
              match cur_sec.kind {
                @ir.SectionKind::Consequences =>
                  match active_slot {
                    Some(slot) => route_slot_block(slot, blk, slots)
                    None =>
                      match blk {
                        @ir.Block::BulletList(items)
                        | @ir.Block::OrderedList(items) =>
                          extract_bold_lead_slots(items, false, slots)
                        _ => ()
                      }
                  }
                @ir.SectionKind::Context | @ir.SectionKind::Evidence =>
                  match blk {
                    @ir.Block::BulletList(items)
                    | @ir.Block::OrderedList(items) =>
                      extract_bold_lead_slots(items, true, slots)
                    _ => ()
                  }
                _ => ()
              }
            }
          None => ()
        }
      }
    }
  }

  let missing_line = if total_lines == 0 {
    1
  } else if body_start_line <= total_lines {
    body_start_line
  } else {
    total_lines
  }
  for ord = 0; ord < req_count; ord = ord + 1 {
    if !seen_required[ord] {
      let name = format_section_alts(schema.required_sections[ord])
      push_plane1(
        diags,
        "E_SECTION_MISSING",
        missing_line,
        1,
        "Missing required H\{sec_level} section '\{sec_hashes} \{name}'",
      )
    }
  }

  if !diags.is_empty() {
    return Err(@ir.sort_diagnostics(diags))
  }
  match fm_opt {
    None =>
      Err(
        @ir.sort_diagnostics([
          @ir.Diagnostic::new(
            "E_FM_MISSING",
            @ir.Plane::Plane1,
            1,
            1,
            "Missing valid YAML frontmatter",
          ),
        ]),
      )
    Some(frontmatter) => {
      let audit = compute_audit(compares, slots.cons_tradeoffs)
      Ok({
        frontmatter,
        doc_title_h1,
        sections,
        compares,
        trees,
        flows,
        metrics,
        unknowns: slots.unknowns,
        unknown_items: slots.unknown_items,
        revisit_thresholds: slots.revisit_thresholds,
        pros: slots.pros,
        cons_tradeoffs: slots.cons_tradeoffs,
        risks: slots.risks,
        adr_refs: parsed.adr_refs,
        audit,
      })
    }
  }
}

///|
/// Parses and validates a single DocDag Profile A ADR document under the
/// Two-Plane Contract (Plane 1 fail-closed, Plane 2 fail-open).
pub fn parse_and_validate(
  source : String,
) -> Result[@ir.DocumentIR, Array[@ir.Diagnostic]] {
  parse_and_validate_with_schema(source, @ir.CorpusSchema::default_profile_a())
}
