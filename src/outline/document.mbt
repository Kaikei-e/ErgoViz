///|
/// Normative effect category derived from an ADR's lifecycle status.
#derive(Eq, Debug)
pub(all) enum Effect {
  Binding
  Pending
  Inactive
  Unstated
}

///|
/// Half-open block slice within a section paired with the 1-based ordinal of
/// the next H3 at `start`.
#derive(Eq, Debug)
pub(all) struct BlockRange {
  start : Int32
  end : Int32
  first_h3 : Int32
}

///|
/// Ordered document section or promoted H3 subsection ready for rendering.
#derive(Eq, Debug)
pub(all) struct DocPart {
  section_index : Int32
  kind : @ir.SectionKind
  heading : Array[@ir.Inline]
  heading_text : String
  promoted_h3 : Int32
  ranges : Array[BlockRange]
}

///|
/// Source block with its 0-based section index and 1-based list item numbers.
#derive(Eq, Debug)
pub(all) struct SourceBlock {
  index : Int32
  block : @ir.Block
  item_numbers : Array[Int32]
}

///|
/// Single consequence slot entry produced from a classified H3 or bold lead.
#derive(Eq, Debug)
pub(all) struct LedgerEntry {
  kind : SlotKind
  anchor : AnchorRef
  title : Array[@ir.Inline]
  lead_rest : Array[@ir.Inline]
  body : Array[SourceBlock]
  children : Array[@ir.Block]
}

///|
/// Partitioned consequence content alternating grouped ledger entries and flow
/// blocks.
#derive(Eq, Debug)
pub(all) enum ConsequencePart {
  Ledger(Array[LedgerEntry])
  Flow(SourceBlock)
}

///|
/// Target section (1-based) and optional anchor locating a text excerpt.
#derive(Eq, Debug)
pub(all) struct TextLocation {
  section_index : Int32
  anchor : AnchorRef?
}

///|
/// Highest-priority relationship between this ADR and a referenced ADR ID.
#derive(Eq, Debug)
pub(all) enum Relation {
  Supersedes
  DependsOn
  Mentioned
}

///|
/// Unified related-ADR entry combining frontmatter edges, references, and
/// Related-section descriptions.
#derive(Eq, Debug)
pub(all) struct RelatedRow {
  id : String
  relation : Relation
  qualifier : String
  description : Array[@ir.Inline]
  children : Array[@ir.Block]
}

///|
fn ascii_lower(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    let code = ch.to_int()
    if code >= 0x41 && code <= 0x5a {
      buf.write_char((code + 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Maps an ADR lifecycle status to its normative effect category.
pub fn effect_of(status : @ir.AdrStatus) -> Effect {
  match status {
    @ir.AdrStatus::Accepted => Effect::Binding
    @ir.AdrStatus::Proposed => Effect::Pending
    @ir.AdrStatus::Superseded | @ir.AdrStatus::Withdrawn => Effect::Inactive
    @ir.AdrStatus::Custom(word) =>
      match ascii_lower(word) {
        "draft" => Effect::Pending
        "deprecated" | "rejected" => Effect::Inactive
        _ => Effect::Unstated
      }
  }
}

///|
fn is_adr_id_terminator(ch : Char) -> Bool {
  ch == ':' || ch == '：' || ch == ' ' || ch == '.'
}

///|
/// Extracts a leading ADR identifier such as `ADR-000024` from an H1 heading.
pub fn adr_id_from_h1(h1 : String?) -> String? {
  let text = match h1 {
    Some(s) => s
    None => return None
  }
  let chars = to_chars(text)
  let len = chars.length()
  if len < 5 {
    return None
  }
  if (chars[0] != 'A' && chars[0] != 'a') ||
    (chars[1] != 'D' && chars[1] != 'd') ||
    (chars[2] != 'R' && chars[2] != 'r') ||
    (chars[3] != '-' && chars[3] != ' ') {
    return None
  }
  let mut i : Int32 = 4
  while i < len && is_ascii_digit(chars[i]) {
    i += 1
  }
  if i == 4 {
    return None
  }
  if i == len || is_adr_id_terminator(chars[i]) {
    Some(chars_slice_to_string(chars, 0, i))
  } else {
    None
  }
}

///|
fn is_ordinal_mark(ch : Char) -> Bool {
  ch == '.' || ch == '．' || ch == ')' || ch == '）'
}

///|
/// Splits a leading numeric ordinal prefix (such as `1.` or `3)`) from an
/// inline sequence, rejecting decimal numbers like `1.5`.
pub fn split_leading_ordinal(
  inlines : Array[@ir.Inline],
) -> (String, Array[@ir.Inline])? {
  if inlines.is_empty() {
    return None
  }
  let first_text = match inlines[0] {
    @ir.Inline::Text(s) => s
    _ => return None
  }
  let chars = to_chars(first_text)
  let len = chars.length()
  let mut i : Int32 = 0
  while i < len && is_ascii_digit(chars[i]) {
    i += 1
  }
  if i == 0 || i >= len || !is_ordinal_mark(chars[i]) {
    return None
  }
  if i + 1 < len {
    if is_ascii_digit(chars[i + 1]) {
      return None
    }
  } else {
    match peek_text_char(inlines, 1, 0) {
      Some((next_ch, _, _)) if is_ascii_digit(next_ch) => return None
      _ => ()
    }
  }
  let ordinal = chars_slice_to_string(chars, 0, i + 1)
  let rem_text = trim_leading_ws(chars_slice_to_string(chars, i + 1, len))
  let rest : Array[@ir.Inline] = []
  if !rem_text.is_empty() {
    rest.push(@ir.Inline::Text(rem_text))
    let mut k : Int32 = 1
    while k < inlines.length() {
      rest.push(inlines[k])
      k += 1
    }
  } else {
    for item in trim_leading_ws_inlines(inlines, 1) {
      rest.push(item)
    }
  }
  Some((ordinal, rest))
}

///|
fn is_omitted_echo_section(sec : @ir.Section, fm : @ir.Frontmatter) -> Bool {
  if sec.blocks.length() != 1 {
    return false
  }
  let para_inlines = match sec.blocks[0] {
    @ir.Block::Paragraph(inlines) => inlines
    _ => return false
  }
  let para_text = trim_ws(inlines_to_plain_text(para_inlines))
  match sec.kind {
    @ir.SectionKind::Status =>
      ascii_lower(para_text) == ascii_lower(trim_ws(fm.status.as_str()))
    @ir.SectionKind::Other("Date") => para_text == trim_ws(fm.date)
    _ => false
  }
}

///|
fn split_decision_section(
  section_index : Int32,
  sec : @ir.Section,
  decision_parts : Array[DocPart],
  alt_parts : Array[DocPart],
) -> Unit {
  let blocks = sec.blocks
  let len = blocks.length()
  let dec_ranges : Array[BlockRange] = []
  let mut h3_count : Int32 = 0
  let mut cur_start : Int32 = -1
  let mut cur_first_h3 : Int32 = 1
  let mut i : Int32 = 0
  while i < len {
    match blocks[i] {
      @ir.Block::Heading(level~, text~, raw_text~) if level == 3 => {
        let trimmed_raw = trim_ws(raw_text)
        if is_alternatives_heading(trimmed_raw) {
          if cur_start >= 0 && cur_start < i {
            dec_ranges.push({
              start: cur_start,
              end: i,
              first_h3: cur_first_h3,
            })
            cur_start = -1
          }
          h3_count += 1
          let promoted_h3 = h3_count
          let body_start = i + 1
          let body_first_h3 = h3_count + 1
          let j = heading_scope_end(blocks, body_start)
          let promoted_ranges : Array[BlockRange] = if body_start < j {
            [{ start: body_start, end: j, first_h3: body_first_h3, }]
          } else {
            []
          }
          alt_parts.push({
            section_index,
            kind: @ir.SectionKind::Alternatives,
            heading: text,
            heading_text: heading_title(text, trimmed_raw),
            promoted_h3,
            ranges: promoted_ranges,
          })
          i = j
        } else {
          if cur_start < 0 {
            cur_start = i
            cur_first_h3 = h3_count + 1
          }
          h3_count += 1
          i += 1
        }
      }
      _ => {
        if cur_start < 0 {
          cur_start = i
          cur_first_h3 = h3_count + 1
        }
        i += 1
      }
    }
  }
  if cur_start >= 0 && cur_start < len {
    dec_ranges.push({ start: cur_start, end: len, first_h3: cur_first_h3, })
  }
  decision_parts.push({
    section_index,
    kind: sec.kind,
    heading: [@ir.Inline::Text(sec.heading)],
    heading_text: sec.heading,
    promoted_h3: 0,
    ranges: dec_ranges,
  })
}

///|
/// Orders document sections for rendering, promoting Alternatives H3 blocks out
/// of Decision sections and omitting frontmatter-echo Status and Date sections.
pub fn document_parts(doc : @ir.DocumentIR) -> Array[DocPart] {
  let decision_parts : Array[DocPart] = []
  let alt_parts : Array[DocPart] = []
  let consequences_parts : Array[DocPart] = []
  let context_parts : Array[DocPart] = []
  let evidence_parts : Array[DocPart] = []
  let other_parts : Array[DocPart] = []
  let status_parts : Array[DocPart] = []
  let related_parts : Array[DocPart] = []

  for idx, sec in doc.sections {
    let section_index = idx + 1
    if is_omitted_echo_section(sec, doc.frontmatter) {
      continue
    }
    if sec.kind == @ir.SectionKind::Decision {
      split_decision_section(section_index, sec, decision_parts, alt_parts)
      continue
    }
    let ranges : Array[BlockRange] = if sec.blocks.is_empty() {
      []
    } else {
      [{ start: 0, end: sec.blocks.length(), first_h3: 1, }]
    }
    let part : DocPart = {
      section_index,
      kind: sec.kind,
      heading: [@ir.Inline::Text(sec.heading)],
      heading_text: sec.heading,
      promoted_h3: 0,
      ranges,
    }
    match sec.kind {
      @ir.SectionKind::Decision => decision_parts.push(part)
      @ir.SectionKind::Alternatives => alt_parts.push(part)
      @ir.SectionKind::Consequences => consequences_parts.push(part)
      @ir.SectionKind::Context => context_parts.push(part)
      @ir.SectionKind::Evidence => evidence_parts.push(part)
      @ir.SectionKind::Other(_) => other_parts.push(part)
      @ir.SectionKind::Status => status_parts.push(part)
      @ir.SectionKind::Related => related_parts.push(part)
    }
  }

  let is_inactive = effect_of(doc.frontmatter.status) == Effect::Inactive
  let has_decision = !decision_parts.is_empty()
  let out : Array[DocPart] = []
  if is_inactive {
    out.append(status_parts)
  }
  if !has_decision {
    out.append(other_parts)
  }
  out.append(decision_parts)
  out.append(alt_parts)
  out.append(consequences_parts)
  out.append(context_parts)
  out.append(evidence_parts)
  if has_decision {
    out.append(other_parts)
  }
  if !is_inactive {
    out.append(status_parts)
  }
  out.append(related_parts)
  out
}

///|
fn make_list_block(ordered : Bool, items : Array[@ir.ListItem]) -> @ir.Block {
  if ordered {
    @ir.Block::OrderedList(items)
  } else {
    @ir.Block::BulletList(items)
  }
}

///|
fn make_source_block(index : Int32, block : @ir.Block) -> SourceBlock {
  match list_block_items(block) {
    Some((_, items)) => {
      let nums : Array[Int32] = []
      let mut i : Int32 = 0
      while i < items.length() {
        nums.push(i + 1)
        i += 1
      }
      { index, block, item_numbers: nums, }
    }
    None => { index, block, item_numbers: [], }
  }
}

///|
/// Splits a list into ledger entries for slot-labelled items and a source block
/// holding the rest. Items matching `within` stay in place because the
/// enclosing H3 already carries that label.
fn split_slot_items(
  block_index : Int32,
  ordered : Bool,
  items : Array[@ir.ListItem],
  within : SlotKind?,
) -> (Array[LedgerEntry], SourceBlock?) {
  let entries : Array[LedgerEntry] = []
  let kept_items : Array[@ir.ListItem] = []
  let kept_numbers : Array[Int32] = []
  for idx, item in items {
    match classify_slot_item(item) {
      Some((kind, split)) if Some(kind) != within =>
        entries.push({
          kind,
          anchor: AnchorRef::ListItem(block_index + 1, idx + 1),
          title: split.lead,
          lead_rest: split.rest,
          body: [],
          children: item.children,
        })
      _ => {
        kept_items.push(item)
        kept_numbers.push(idx + 1)
      }
    }
  }
  let kept : SourceBlock? = if kept_items.is_empty() {
    None
  } else {
    Some({
      index: block_index,
      block: make_list_block(ordered, kept_items),
      item_numbers: kept_numbers,
    })
  }
  (entries, kept)
}

///|
fn classify_slot_item(item : @ir.ListItem) -> (SlotKind, LeadSplit)? {
  match split_lead(item) {
    Some(split) =>
      match classify_slot_key(split.key) {
        Some(kind) => Some((kind, split))
        None => None
      }
    None => None
  }
}

///|
/// Returns the index of the next heading at level 3 or above, starting at
/// `start`.
fn heading_scope_end(blocks : Array[@ir.Block], start : Int32) -> Int32 {
  let mut i = start
  while i < blocks.length() {
    match blocks[i] {
      @ir.Block::Heading(level~, ..) if level <= 3 => return i
      _ => i += 1
    }
  }
  blocks.length()
}

///|
/// Builds the ledger entries for one slot-labelled H3 and the blocks up to
/// `end`. Items labelled with a different slot become entries of their own.
fn ledger_entries_for_heading(
  blocks : Array[@ir.Block],
  heading_index : Int32,
  end : Int32,
  kind : SlotKind,
  title : Array[@ir.Inline],
  h3_ordinal : Int32,
) -> Array[LedgerEntry] {
  let body : Array[SourceBlock] = []
  let moved : Array[LedgerEntry] = []
  for k = heading_index + 1; k < end; k = k + 1 {
    match list_block_items(blocks[k]) {
      Some((ordered, items)) => {
        let (entries, kept) = split_slot_items(k, ordered, items, Some(kind))
        moved.append(entries)
        if kept is Some(block) {
          body.push(block)
        }
      }
      None => body.push(make_source_block(k, blocks[k]))
    }
  }
  // Drop the H3 entry only when all of its content moved out.
  if body.is_empty() && !moved.is_empty() {
    return moved
  }
  let entries : Array[LedgerEntry] = [
    {
      kind,
      anchor: AnchorRef::Heading(h3_ordinal),
      title,
      lead_rest: [],
      body,
      children: [],
    },
  ]
  entries.append(moved)
  entries
}

///|
/// Partitions a Consequences section's blocks into grouped slot ledger entries
/// and remaining flow blocks without dropping or duplicating content.
pub fn consequence_parts(blocks : Array[@ir.Block]) -> Array[ConsequencePart] {
  let parts : Array[ConsequencePart] = []
  let mut pending : Array[LedgerEntry] = []
  fn push_flow(block : SourceBlock) -> Unit {
    if !pending.is_empty() {
      parts.push(ConsequencePart::Ledger(pending))
      pending = []
    }
    parts.push(ConsequencePart::Flow(block))
  }

  let mut h3_ordinal : Int32 = 0
  let mut i : Int32 = 0
  while i < blocks.length() {
    let block = blocks[i]
    let mut next = i + 1
    match block {
      @ir.Block::Heading(level=3, text~, raw_text~) => {
        h3_ordinal += 1
        match classify_slot_heading(raw_text) {
          Some(kind) => {
            next = heading_scope_end(blocks, i + 1)
            pending.append(
              ledger_entries_for_heading(
                blocks, i, next, kind, text, h3_ordinal,
              ),
            )
          }
          None => push_flow(make_source_block(i, block))
        }
      }
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) => {
        let ordered = block is @ir.Block::OrderedList(_)
        let (entries, kept) = split_slot_items(i, ordered, items, None)
        pending.append(entries)
        if kept is Some(rest) {
          push_flow(rest)
        }
      }
      _ => push_flow(make_source_block(i, block))
    }
    i = next
  }
  if !pending.is_empty() {
    parts.push(ConsequencePart::Ledger(pending))
  }
  parts
}

///|
fn join_non_empty_cells(
  cells : Array[Array[@ir.Inline]],
  sep : String,
) -> String {
  let buf = StringBuilder()
  for cell in cells {
    let t = trim_ws(inlines_to_plain_text(cell))
    if !t.is_empty() {
      if !buf.is_empty() {
        buf.write_string(sep)
      }
      buf.write_string(t)
    }
  }
  buf.to_string()
}

///|
fn collect_slot_item_texts(
  blocks : Array[@ir.Block],
  out : Array[String],
) -> Unit {
  for block in blocks {
    match block {
      @ir.Block::Paragraph(inlines) => {
        let t = trim_ws(inlines_to_plain_text(inlines))
        if !t.is_empty() {
          out.push(t)
        }
      }
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        for item in items {
          let t = trim_ws(inlines_to_plain_text(item.inlines))
          if !t.is_empty() {
            out.push(t)
          }
          collect_slot_item_texts(item.children, out)
        }
      @ir.Block::CodeBlock(code~, ..) => {
        let t = trim_ws(code)
        if !t.is_empty() {
          out.push(t)
        }
      }
      @ir.Block::Table(rows~, ..) =>
        for row in rows {
          let t = join_non_empty_cells(row, " / ")
          if !t.is_empty() {
            out.push(t)
          }
        }
      @ir.Block::Heading(..)
      | @ir.Block::Compare(_)
      | @ir.Block::Tree(_)
      | @ir.Block::Flow(_)
      | @ir.Block::Metrics(_) => ()
    }
  }
}

///|
/// Extracts trimmed plain-text items from list items, paragraphs, code blocks,
/// and table rows, skipping empty entries.
pub fn slot_item_texts(blocks : Array[@ir.Block]) -> Array[String] {
  let out : Array[String] = []
  collect_slot_item_texts(blocks, out)
  out
}

///|
fn table_row_contains_text(
  cells : Array[Array[@ir.Inline]],
  text : String,
) -> Bool {
  join_non_empty_cells(cells, " / ").contains(text) ||
  join_non_empty_cells(cells, " | ").contains(text)
}

///|
fn list_item_contains_text(item : @ir.ListItem, text : String) -> Bool {
  if inlines_to_plain_text(item.inlines).contains(text) {
    return true
  }
  for child in item.children {
    if block_contains_text(child, text) {
      return true
    }
  }
  false
}

///|
fn block_contains_text(block : @ir.Block, text : String) -> Bool {
  match block {
    @ir.Block::Heading(text=inlines, raw_text~, ..) =>
      heading_title(inlines, raw_text).contains(text)
    @ir.Block::Paragraph(inlines) =>
      inlines_to_plain_text(inlines).contains(text)
    @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) => {
      for item in items {
        if list_item_contains_text(item, text) {
          return true
        }
      }
      false
    }
    @ir.Block::CodeBlock(code~, ..) => code.contains(text)
    @ir.Block::Table(headers~, rows~) => {
      if table_row_contains_text(headers, text) {
        return true
      }
      for row in rows {
        if table_row_contains_text(row, text) {
          return true
        }
      }
      false
    }
    @ir.Block::Compare(cb) =>
      ("Decision comparison: " + cb.verdict).contains(text)
    @ir.Block::Tree(tb) => tb.title.contains(text)
    @ir.Block::Flow(fb) => fb.title.contains(text)
    @ir.Block::Metrics(mb) => mb.title.contains(text)
  }
}

///|
fn locate_text_in_section(
  section_index : Int32,
  blocks : Array[@ir.Block],
  text : String,
) -> TextLocation? {
  let mut h3_ord : Int32 = 0
  for b_idx, block in blocks {
    match list_block_items(block) {
      Some((_, items)) =>
        for item_idx, item in items {
          if list_item_contains_text(item, text) {
            return Some({
              section_index,
              anchor: Some(AnchorRef::ListItem(b_idx + 1, item_idx + 1)),
            })
          }
        }
      None => {
        match block {
          @ir.Block::Heading(level~, ..) if level == 3 => h3_ord += 1
          _ => ()
        }
        if block_contains_text(block, text) {
          let anchor = if h3_ord > 0 {
            Some(AnchorRef::Heading(h3_ord))
          } else {
            None
          }
          return Some({ section_index, anchor, })
        }
      }
    }
  }
  None
}

///|
/// Searches Consequences, then Context, then Evidence sections for the first
/// top-level block whose plain text contains `text`.
pub fn locate_text(
  sections : Array[@ir.Section],
  text : String,
) -> TextLocation? {
  if text.is_empty() {
    return None
  }
  let search_order : Array[@ir.SectionKind] = [
    @ir.SectionKind::Consequences,
    @ir.SectionKind::Context,
    @ir.SectionKind::Evidence,
  ]
  for target_kind in search_order {
    for idx, sec in sections {
      if sec.kind == target_kind {
        match locate_text_in_section(idx + 1, sec.blocks, text) {
          Some(loc) => return Some(loc)
          None => ()
        }
      }
    }
  }
  None
}

///|
fn relation_rank(rel : Relation) -> Int32 {
  match rel {
    Relation::Supersedes => 0
    Relation::DependsOn => 1
    Relation::Mentioned => 2
  }
}

///|
fn next_unicode_scalar(s : String, idx : Int32) -> (Int32, Int32) {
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
fn compare_unicode_scalar(a : String, b : String) -> Int32 {
  let len_a = a.length()
  let len_b = b.length()
  let mut i : Int32 = 0
  let mut j : Int32 = 0
  while i < len_a && j < len_b {
    let (cp_a, step_a) = next_unicode_scalar(a, i)
    let (cp_b, step_b) = next_unicode_scalar(b, j)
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
fn self_adr_digits(h1 : String?) -> String? {
  match adr_id_from_h1(h1) {
    Some(id) => {
      let chars = to_chars(id)
      // adr_id_from_h1 always matches 3 ASCII letters + separator + digits.
      Some(chars_slice_to_string(chars, 4, chars.length()))
    }
    None => None
  }
}

///|
/// Builds the unified, sorted related-ADR rows from frontmatter edges, document
/// references, and Related-section reference tables, excluding the document's
/// own ADR number.
pub fn related_rows(doc : @ir.DocumentIR) -> Array[RelatedRow] {
  let self_id = self_adr_digits(doc.doc_title_h1)
  let rel_map : Map[String, Relation] = Map([])
  let ids : Array[String] = []
  let meta_map : Map[String, (String, Array[@ir.Inline], Array[@ir.Block])] = Map([],
  )
  fn record_id(id : String, rel : Relation) -> Unit {
    if self_id == Some(id) {
      return
    }
    match rel_map.get(id) {
      None => {
        rel_map[id] = rel
        ids.push(id)
      }
      Some(existing) =>
        if relation_rank(rel) < relation_rank(existing) {
          rel_map[id] = rel
        }
    }
  }

  for id in doc.frontmatter.supersedes {
    record_id(id, Relation::Supersedes)
  }
  for id in doc.frontmatter.depends_on {
    record_id(id, Relation::DependsOn)
  }
  for id in doc.adr_refs {
    record_id(id, Relation::Mentioned)
  }
  for sec in doc.sections {
    if sec.kind == @ir.SectionKind::Related {
      match ref_table(sec.blocks) {
        Some(tbl) =>
          match list_block_items(sec.blocks[tbl.block_index]) {
            Some((_, items)) =>
              for row in tbl.rows {
                let row_children : Array[@ir.Block] = match row.anchor {
                  AnchorRef::ListItem(_, item_ord) =>
                    if item_ord >= 1 && item_ord <= items.length() {
                      items[item_ord - 1].children
                    } else {
                      []
                    }
                  AnchorRef::Heading(_) => []
                }
                for id in row.ids {
                  record_id(id, Relation::Mentioned)
                  if self_id != Some(id) && !meta_map.contains(id) {
                    meta_map[id] = (
                      row.qualifier,
                      row.description,
                      row_children,
                    )
                  }
                }
              }
            None => ()
          }
        None => ()
      }
    }
  }

  let rows : Array[RelatedRow] = []
  for id in ids {
    let relation = match rel_map.get(id) {
      Some(r) => r
      None => Relation::Mentioned
    }
    let (qualifier, description, children) = match meta_map.get(id) {
      Some(meta) => meta
      None => ("", [], [])
    }
    rows.push({ id, relation, qualifier, description, children, })
  }
  rows.sort_by(fn(a, b) {
    let ra = relation_rank(a.relation)
    let rb = relation_rank(b.relation)
    if ra != rb {
      ra.compare(rb)
    } else {
      compare_unicode_scalar(a.id, b.id)
    }
  })
  rows
}
