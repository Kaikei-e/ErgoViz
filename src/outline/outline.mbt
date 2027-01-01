///|
fn heading_title(text : Array[@ir.Inline], raw_text : String) -> String {
  if text.is_empty() {
    raw_text
  } else {
    inlines_to_plain_text(text)
  }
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
    @ir.Inline::LabeledAdrRef(id~, label~) => {
      ignore(label)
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
      (@ir.Inline::Text(sep), @ir.Inline::LabeledAdrRef(id=next_id, label~)) if is_ref_separator(
          sep,
        ) => {
        ignore(label)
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
