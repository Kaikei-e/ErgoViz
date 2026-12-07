///|
priv struct ScopeStats {
  mut item_count : Int32
  refs : Array[String]
  seen_refs : Map[String, Bool]
  mut code_count : Int32
  mut code_refs : Int32
  mut links : Int32
}

///|
fn ScopeStats::new() -> ScopeStats {
  {
    item_count: 0,
    refs: [],
    seen_refs: Map([]),
    code_count: 0,
    code_refs: 0,
    links: 0,
  }
}

///|
fn has_http_scheme(chars : Array[Char], start : Int32, end : Int32) -> Bool {
  let len = end - start
  if len <= 7 {
    return false
  }
  if chars[start] != 'h' ||
    chars[start + 1] != 't' ||
    chars[start + 2] != 't' ||
    chars[start + 3] != 'p' {
    return false
  }
  if chars[start + 4] == ':' &&
    chars[start + 5] == '/' &&
    chars[start + 6] == '/' {
    return true
  }
  len > 8 &&
  chars[start + 4] == 's' &&
  chars[start + 5] == ':' &&
  chars[start + 6] == '/' &&
  chars[start + 7] == '/'
}

///|
fn is_url_code(code : String) -> Bool {
  let chars = to_chars(code)
  let len = chars.length()
  let mut i : Int32 = 0
  while i < len {
    if is_ws(chars[i]) {
      return false
    }
    i += 1
  }
  has_http_scheme(chars, 0, len)
}

///|
fn count_text_urls(text : String) -> Int32 {
  let chars = to_chars(text)
  let len = chars.length()
  let mut count : Int32 = 0
  let mut i : Int32 = 0
  while i < len {
    while i < len && is_ws(chars[i]) {
      i += 1
    }
    let start = i
    while i < len && !is_ws(chars[i]) {
      i += 1
    }
    if i > start && has_http_scheme(chars, start, i) {
      count += 1
    }
  }
  count
}

///|
fn ScopeStats::visit_inlines_inner(
  self : ScopeStats,
  inlines : Array[@ir.Inline],
  count_links : Bool,
) -> Unit {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) =>
        if count_links {
          self.links += count_text_urls(text)
        }
      @ir.Inline::Code(code) => {
        self.code_count += 1
        if is_code_citation(code) {
          self.code_refs += 1
        }
        if count_links && is_url_code(code) {
          self.links += 1
        }
      }
      @ir.Inline::Strong(children) | @ir.Inline::Emphasis(children) =>
        self.visit_inlines_inner(children, count_links)
      @ir.Inline::Link(text~, url~) => {
        ignore(url)
        if count_links {
          self.links += 1
        }
        // Visit link text for code/ADR stats without double-counting link URLs.
        self.visit_inlines_inner(text, false)
      }
      @ir.Inline::AdrRef(id) =>
        if !self.seen_refs.contains(id) {
          self.seen_refs[id] = true
          self.refs.push(id)
        }
    }
  }
}

///|
fn ScopeStats::visit_inlines(
  self : ScopeStats,
  inlines : Array[@ir.Inline],
) -> Unit {
  self.visit_inlines_inner(inlines, true)
}

///|
fn ScopeStats::visit_block(self : ScopeStats, block : @ir.Block) -> Unit {
  match block {
    @ir.Block::Heading(text~, ..) => self.visit_inlines(text)
    @ir.Block::Paragraph(inlines) => self.visit_inlines(inlines)
    @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
      for item in items {
        self.item_count += 1
        self.visit_inlines(item.inlines)
        self.visit_blocks(item.children)
      }
    @ir.Block::CodeBlock(..) => self.code_count += 1
    @ir.Block::Table(headers~, rows~) => {
      for cell in headers {
        self.visit_inlines(cell)
      }
      for row in rows {
        for cell in row {
          self.visit_inlines(cell)
        }
      }
    }
    @ir.Block::Compare(_)
    | @ir.Block::Tree(_)
    | @ir.Block::Flow(_)
    | @ir.Block::Metrics(_) => ()
  }
}

///|
fn ScopeStats::visit_blocks(
  self : ScopeStats,
  blocks : Array[@ir.Block],
) -> Unit {
  for block in blocks {
    self.visit_block(block)
  }
}

///|
fn ScopeStats::visit_blocks_range(
  self : ScopeStats,
  blocks : Array[@ir.Block],
  start : Int32,
  end : Int32,
) -> Unit {
  let mut i = start
  while i < end {
    self.visit_block(blocks[i])
    i += 1
  }
}

///|
fn heading_title(text : Array[@ir.Inline], raw_text : String) -> String {
  if text.is_empty() {
    raw_text
  } else {
    inlines_to_plain_text(text)
  }
}

///|
fn find_h3_indices(blocks : Array[@ir.Block]) -> Array[Int32] {
  let out : Array[Int32] = []
  let len = blocks.length()
  let mut i : Int32 = 0
  while i < len {
    match blocks[i] {
      @ir.Block::Heading(level~, ..) if level == 3 => out.push(i)
      _ => ()
    }
    i += 1
  }
  out
}

///|
fn h3_scope_end(blocks : Array[@ir.Block], h3_idx : Int32) -> Int32 {
  let len = blocks.length()
  let mut i = h3_idx + 1
  while i < len {
    match blocks[i] {
      @ir.Block::Heading(level~, ..) if level <= 3 => return i
      _ => i += 1
    }
  }
  len
}

///|
fn count_split_lead_matches(items : Array[@ir.ListItem]) -> Int32 {
  let mut matched : Int32 = 0
  for item in items {
    match split_lead(item) {
      Some(_) => matched += 1
      None => ()
    }
  }
  matched
}

///|
fn list_block_items(block : @ir.Block) -> (Bool, Array[@ir.ListItem])? {
  match block {
    @ir.Block::BulletList(items) => Some((false, items))
    @ir.Block::OrderedList(items) => Some((true, items))
    _ => None
  }
}

///|
/// Returns true iff `code` is a deterministic file/line code citation without
/// whitespace, containing `/` or `.`, and ending with `:<digits>(-<digits>|,<digits>)*`.
pub fn is_code_citation(code : String) -> Bool {
  let chars = to_chars(code)
  let len = chars.length()
  if len == 0 {
    return false
  }
  let mut colon_idx : Int32 = -1
  let mut i : Int32 = 0
  while i < len {
    let ch = chars[i]
    if is_ws(ch) {
      return false
    }
    if ch == ':' {
      colon_idx = i
    }
    i += 1
  }
  if colon_idx <= 0 {
    return false
  }
  let mut has_path_marker = false
  let mut j : Int32 = 0
  while j < colon_idx {
    let ch = chars[j]
    if ch == '/' || ch == '.' {
      has_path_marker = true
      break
    }
    j += 1
  }
  if !has_path_marker {
    return false
  }

  let mut pos = colon_idx + 1
  let first_start = pos
  while pos < len && is_ascii_digit(chars[pos]) {
    pos += 1
  }
  if pos == first_start {
    return false
  }
  while pos < len {
    let sep = chars[pos]
    if sep != '-' && sep != ',' {
      return false
    }
    pos += 1
    let seg_start = pos
    while pos < len && is_ascii_digit(chars[pos]) {
      pos += 1
    }
    if pos == seg_start {
      return false
    }
  }
  true
}

///|
/// Recursively counts `(code_refs, links)` across all blocks.
pub fn citation_counts(blocks : Array[@ir.Block]) -> (Int32, Int32) {
  let stats = ScopeStats::new()
  stats.visit_blocks(blocks)
  (stats.code_refs, stats.links)
}

///|
/// Extracts decision map items from a section's blocks (H3 headings if >= 2,
/// otherwise the first majority bold-lead list with >= 2 items).
pub fn decision_items(blocks : Array[@ir.Block]) -> Array[DecisionItem] {
  let h3s = find_h3_indices(blocks)
  if h3s.length() >= 2 {
    let out : Array[DecisionItem] = []
    let mut ord : Int32 = 1
    for h3_idx in h3s {
      match blocks[h3_idx] {
        @ir.Block::Heading(text~, raw_text~, ..) => {
          let stats = ScopeStats::new()
          stats.visit_blocks_range(
            blocks,
            h3_idx + 1,
            h3_scope_end(blocks, h3_idx),
          )
          out.push({
            anchor: AnchorRef::Heading(ord),
            title: heading_title(text, raw_text),
            item_count: stats.item_count,
            refs: stats.refs,
            code_count: stats.code_count,
          })
          ord += 1
        }
        _ => ()
      }
    }
    return out
  }

  let len = blocks.length()
  let mut b_idx : Int32 = 0
  while b_idx < len {
    match list_block_items(blocks[b_idx]) {
      Some((_, items)) =>
        if items.length() >= 2 &&
          count_split_lead_matches(items) * 2 > items.length() {
          let out : Array[DecisionItem] = []
          let mut j : Int32 = 0
          while j < items.length() {
            let item = items[j]
            let title = match split_lead(item) {
              Some(split) => split.key
              None => trim_ws(inlines_to_plain_text(item.inlines))
            }
            let stats = ScopeStats::new()
            stats.visit_inlines(item.inlines)
            stats.visit_blocks(item.children)
            out.push({
              anchor: AnchorRef::ListItem(b_idx + 1, j + 1),
              title,
              item_count: stats.item_count,
              refs: stats.refs,
              code_count: stats.code_count,
            })
            j += 1
          }
          return out
        }
      None => ()
    }
    b_idx += 1
  }
  []
}

///|
fn build_option_item(
  raw : @ir.ListItem,
  index : Int32,
  allow_sub_options : Bool,
) -> OptionItem {
  let (title, verdict, rest) = match split_lead(raw) {
    Some(split) => {
      let (v, t, r) = verdict_of(split.lead, split.rest)
      (t, v, r)
    }
    None => ([], Verdict::Unmarked, raw.inlines)
  }
  if !allow_sub_options {
    return {
      index,
      title,
      verdict,
      rest,
      children: raw.children,
      sub_options: [],
    }
  }

  let mut sub_block_idx : Int32 = -1
  let mut sub_raw_items : Array[@ir.ListItem] = []
  let c_len = raw.children.length()
  let mut ci : Int32 = 0
  while ci < c_len {
    match list_block_items(raw.children[ci]) {
      Some((_, sub_items)) => {
        let matched = count_split_lead_matches(sub_items)
        if matched >= 2 && matched * 2 > sub_items.length() {
          sub_block_idx = ci
          sub_raw_items = sub_items
          break
        }
      }
      None => ()
    }
    ci += 1
  }

  if sub_block_idx < 0 {
    return {
      index,
      title,
      verdict,
      rest,
      children: raw.children,
      sub_options: [],
    }
  }

  let remaining_children : Array[@ir.Block] = []
  let mut k : Int32 = 0
  while k < c_len {
    if k != sub_block_idx {
      remaining_children.push(raw.children[k])
    }
    k += 1
  }
  let sub_options : Array[OptionItem] = []
  let mut sj : Int32 = 0
  while sj < sub_raw_items.length() {
    sub_options.push(build_option_item(sub_raw_items[sj], sj + 1, false))
    sj += 1
  }
  { index, title, verdict, rest, children: remaining_children, sub_options, }
}

///|
/// Extracts option card lists from every top-level list block where `split_lead`
/// succeeds for more than half of the items.
pub fn option_lists(blocks : Array[@ir.Block]) -> Array[OptionList] {
  let out : Array[OptionList] = []
  let len = blocks.length()
  let mut b_idx : Int32 = 0
  while b_idx < len {
    match list_block_items(blocks[b_idx]) {
      Some((ordered, raw_items)) =>
        if count_split_lead_matches(raw_items) * 2 > raw_items.length() {
          let items : Array[OptionItem] = []
          let mut j : Int32 = 0
          while j < raw_items.length() {
            items.push(build_option_item(raw_items[j], j + 1, true))
            j += 1
          }
          out.push({ block_index: b_idx, ordered, items, })
        }
      None => ()
    }
    b_idx += 1
  }
  out
}

///|
/// Extracts evidence index groups from a section's blocks (H3 headings if >= 1,
/// otherwise the first majority bold-lead list).
pub fn evidence_groups(blocks : Array[@ir.Block]) -> Array[EvidenceGroup] {
  let h3s = find_h3_indices(blocks)
  if !h3s.is_empty() {
    let out : Array[EvidenceGroup] = []
    let mut ord : Int32 = 1
    for h3_idx in h3s {
      match blocks[h3_idx] {
        @ir.Block::Heading(text~, raw_text~, ..) => {
          let stats = ScopeStats::new()
          stats.visit_blocks_range(
            blocks,
            h3_idx + 1,
            h3_scope_end(blocks, h3_idx),
          )
          out.push({
            anchor: AnchorRef::Heading(ord),
            title: heading_title(text, raw_text),
            item_count: stats.item_count,
            code_refs: stats.code_refs,
            links: stats.links,
            adr_refs: stats.refs.length(),
          })
          ord += 1
        }
        _ => ()
      }
    }
    return out
  }

  let len = blocks.length()
  let mut b_idx : Int32 = 0
  while b_idx < len {
    match list_block_items(blocks[b_idx]) {
      Some((_, items)) =>
        if count_split_lead_matches(items) * 2 > items.length() {
          let out : Array[EvidenceGroup] = []
          let mut j : Int32 = 0
          while j < items.length() {
            let item = items[j]
            let title = match split_lead(item) {
              Some(split) => split.key
              None => trim_ws(inlines_to_plain_text(item.inlines))
            }
            let stats = ScopeStats::new()
            stats.visit_inlines(item.inlines)
            stats.visit_blocks(item.children)
            out.push({
              anchor: AnchorRef::ListItem(b_idx + 1, j + 1),
              title,
              item_count: stats.item_count,
              code_refs: stats.code_refs,
              links: stats.links,
              adr_refs: stats.refs.length(),
            })
            j += 1
          }
          return out
        }
      None => ()
    }
    b_idx += 1
  }
  []
}

///|
fn is_ref_separator(sep : String) -> Bool {
  for ch in sep {
    if ch != '・' && ch != '、' && ch != ',' && !is_ws(ch) {
      return false
    }
  }
  true
}

///|
fn skip_ws_in_cursor(
  inlines : Array[@ir.Inline],
  start_i : Int32,
  start_c : Int32,
) -> (Int32, Int32) {
  let len = inlines.length()
  let mut i = start_i
  let mut c = start_c
  while i < len {
    match inlines[i] {
      @ir.Inline::Text(s) => {
        let cs = to_chars(s)
        let c_len = cs.length()
        while c < c_len && is_ws(cs[c]) {
          c += 1
        }
        if c < c_len {
          return (i, c)
        }
        i += 1
        c = 0
      }
      _ => return (i, c)
    }
  }
  (i, c)
}

///|
fn collect_from_cursor(
  inlines : Array[@ir.Inline],
  start_i : Int32,
  start_c : Int32,
) -> Array[@ir.Inline] {
  let (i0, c0) = skip_ws_in_cursor(inlines, start_i, start_c)
  let out : Array[@ir.Inline] = []
  let len = inlines.length()
  let mut i = i0
  if i < len {
    match inlines[i] {
      @ir.Inline::Text(s) if c0 > 0 => {
        let cs = to_chars(s)
        let rest_s = chars_slice_to_string(cs, c0, cs.length())
        if !rest_s.is_empty() {
          out.push(@ir.Inline::Text(rest_s))
        }
        i += 1
      }
      _ => ()
    }
  }
  while i < len {
    out.push(inlines[i])
    i += 1
  }
  out
}

///|
fn parse_ref_row(
  inlines : Array[@ir.Inline],
) -> (Array[String], String, Array[@ir.Inline])? {
  let len = inlines.length()
  let mut pos : Int32 = 0
  while pos < len {
    match inlines[pos] {
      @ir.Inline::Text(s) if trim_ws(s).is_empty() => pos += 1
      _ => break
    }
  }
  if pos >= len {
    return None
  }
  let ids : Array[String] = []
  match inlines[pos] {
    @ir.Inline::AdrRef(id) => {
      ids.push(id)
      pos += 1
    }
    _ => return None
  }

  while pos + 1 < len {
    match (inlines[pos], inlines[pos + 1]) {
      (@ir.Inline::Text(sep), @ir.Inline::AdrRef(next_id)) if is_ref_separator(
          sep,
        ) => {
        ids.push(next_id)
        pos += 2
      }
      _ => break
    }
  }

  let (i0, c0) = skip_ws_in_cursor(inlines, pos, 0)
  if i0 >= len {
    return None
  }
  let (i_after_qual, c_after_qual, qualifier) = match inlines[i0] {
    @ir.Inline::Text(s) => {
      let cs = to_chars(s)
      let ch = cs[c0]
      if is_colon_delim(ch) {
        let desc = collect_from_cursor(inlines, i0, c0 + 1)
        return Some((ids, "", desc))
      }
      if ch != '（' && ch != '(' {
        return None
      }
      let open_ch = ch
      let close_ch = if open_ch == '（' { '）' } else { ')' }
      let mut depth : Int32 = 1
      let qual_buf = StringBuilder()
      let mut cur_i = i0
      let mut cur_c = c0 + 1
      while cur_i < len && depth > 0 {
        match inlines[cur_i] {
          @ir.Inline::Text(ts) => {
            let tcs = to_chars(ts)
            let t_len = tcs.length()
            while cur_c < t_len && depth > 0 {
              let tc = tcs[cur_c]
              cur_c += 1
              if tc == open_ch {
                depth += 1
                qual_buf.write_char(tc)
              } else if tc == close_ch {
                depth -= 1
                if depth > 0 {
                  qual_buf.write_char(tc)
                }
              } else {
                qual_buf.write_char(tc)
              }
            }
            if depth > 0 || cur_c >= t_len {
              cur_i += 1
              cur_c = 0
            }
          }
          other => {
            write_inline_plain_text(qual_buf, other)
            cur_i += 1
            cur_c = 0
          }
        }
      }
      if depth != 0 {
        return None
      }
      (cur_i, cur_c, trim_ws(qual_buf.to_string()))
    }
    _ => return None
  }

  let (i_delim, c_delim) = skip_ws_in_cursor(
    inlines, i_after_qual, c_after_qual,
  )
  if i_delim >= len {
    return None
  }
  match inlines[i_delim] {
    @ir.Inline::Text(s) => {
      let cs = to_chars(s)
      if c_delim < cs.length() && is_colon_delim(cs[c_delim]) {
        let desc = collect_from_cursor(inlines, i_delim, c_delim + 1)
        Some((ids, qualifier, desc))
      } else {
        None
      }
    }
    _ => None
  }
}

///|
/// Extracts the first top-level list block containing at least one related-ADR
/// row (`[[NNNN]]... (qualifier)? : description`).
pub fn ref_table(blocks : Array[@ir.Block]) -> RefTable? {
  let len = blocks.length()
  let mut b_idx : Int32 = 0
  while b_idx < len {
    match list_block_items(blocks[b_idx]) {
      Some((_, items)) => {
        let rows : Array[RefRow] = []
        let leftovers : Array[Int32] = []
        let mut j : Int32 = 0
        while j < items.length() {
          match parse_ref_row(items[j].inlines) {
            Some((ids, qualifier, description)) =>
              rows.push({
                anchor: AnchorRef::ListItem(b_idx + 1, j + 1),
                ids,
                qualifier,
                description,
              })
            None => leftovers.push(j + 1)
          }
          j += 1
        }
        if !rows.is_empty() {
          return Some({ block_index: b_idx, rows, leftovers, })
        }
      }
      None => ()
    }
    b_idx += 1
  }
  None
}
