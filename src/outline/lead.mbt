///|
fn is_ws(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == '\u{3000}'
}

///|
fn is_ascii_digit(ch : Char) -> Bool {
  ch >= '0' && ch <= '9'
}

///|
fn is_lead_delim(ch : Char) -> Bool {
  ch == '。' || ch == '：' || ch == ':' || ch == '.'
}

///|
fn is_colon_delim(ch : Char) -> Bool {
  ch == '：' || ch == ':'
}

///|
fn to_chars(s : String) -> Array[Char] {
  let out : Array[Char] = []
  for ch in s {
    out.push(ch)
  }
  out
}

///|
fn chars_slice_to_string(
  chars : Array[Char],
  start : Int32,
  end : Int32,
) -> String {
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    buf.write_char(chars[i])
    i += 1
  }
  buf.to_string()
}

///|
fn trim_ws(s : String) -> String {
  let chars = to_chars(s)
  let len = chars.length()
  let mut start = 0
  while start < len && is_ws(chars[start]) {
    start += 1
  }
  let mut end = len
  while end > start && is_ws(chars[end - 1]) {
    end -= 1
  }
  if start == 0 && end == len {
    s
  } else {
    chars_slice_to_string(chars, start, end)
  }
}

///|
fn trim_leading_ws(s : String) -> String {
  let chars = to_chars(s)
  let len = chars.length()
  let mut start = 0
  while start < len && is_ws(chars[start]) {
    start += 1
  }
  if start == 0 {
    s
  } else {
    chars_slice_to_string(chars, start, len)
  }
}

///|
fn write_inline_plain_text(buf : StringBuilder, item : @ir.Inline) -> Unit {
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
    @ir.Inline::LabeledAdrRef(id~, label~) => {
      ignore(id)
      buf.write_string(label)
    }
  }
}

///|
fn write_inlines_plain_text(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
) -> Unit {
  for item in inlines {
    write_inline_plain_text(buf, item)
  }
}

///|
fn inlines_to_plain_text(inlines : Array[@ir.Inline]) -> String {
  let buf = StringBuilder()
  write_inlines_plain_text(buf, inlines)
  buf.to_string()
}

///|
/// Checks whether character offset `target` lands on an inline boundary or
/// inside a `Text` inline rather than strictly inside an atomic `Code`/`AdrRef`.
fn can_cut_inlines_at(inlines : Array[@ir.Inline], target : Int32) -> Bool {
  let mut pos : Int32 = 0
  let mut done = false
  let mut allowed = false
  fn walk(items : Array[@ir.Inline]) -> Unit {
    for item in items {
      if done {
        return
      }
      if pos == target {
        done = true
        allowed = true
        return
      }
      match item {
        @ir.Inline::Text(s) => {
          let n = to_chars(s).length()
          if target <= pos + n {
            done = true
            allowed = true
            return
          }
          pos += n
        }
        @ir.Inline::Code(s) => {
          let n = to_chars(s).length()
          if target < pos + n {
            done = true
            allowed = false
            return
          }
          pos += n
        }
        @ir.Inline::AdrRef(id) => {
          let n = to_chars(id).length() + 4
          if target < pos + n {
            done = true
            allowed = false
            return
          }
          pos += n
        }
        @ir.Inline::LabeledAdrRef(id~, label~) => {
          ignore(id)
          let n = to_chars(label).length()
          if target < pos + n {
            done = true
            allowed = false
            return
          }
          pos += n
        }
        @ir.Inline::Strong(children) | @ir.Inline::Emphasis(children) =>
          walk(children)
        @ir.Inline::Link(text~, url~) => {
          ignore(url)
          walk(text)
        }
      }
    }
  }
  walk(inlines)
  if done {
    allowed
  } else {
    pos == target
  }
}

///|
fn take_inlines_prefix_chars(
  inlines : Array[@ir.Inline],
  max_chars : Int32,
) -> Array[@ir.Inline] {
  let mut rem = max_chars
  fn walk(items : Array[@ir.Inline]) -> Array[@ir.Inline] {
    let out : Array[@ir.Inline] = []
    for item in items {
      if rem <= 0 {
        break
      }
      match item {
        @ir.Inline::Text(s) => {
          let cs = to_chars(s)
          let n = cs.length()
          if n <= rem {
            out.push(item)
            rem -= n
          } else {
            let sliced = chars_slice_to_string(cs, 0, rem)
            if !sliced.is_empty() {
              out.push(@ir.Inline::Text(sliced))
            }
            rem = 0
          }
        }
        @ir.Inline::Code(s) => {
          let n = to_chars(s).length()
          if n <= rem {
            out.push(item)
            rem -= n
          } else {
            rem = 0
          }
        }
        @ir.Inline::AdrRef(id) => {
          let n = to_chars(id).length() + 4
          if n <= rem {
            out.push(item)
            rem -= n
          } else {
            rem = 0
          }
        }
        @ir.Inline::LabeledAdrRef(id~, label~) => {
          ignore(id)
          let n = to_chars(label).length()
          if n <= rem {
            out.push(item)
            rem -= n
          } else {
            rem = 0
          }
        }
        @ir.Inline::Strong(children) => {
          let sub = walk(children)
          if !sub.is_empty() {
            out.push(@ir.Inline::Strong(sub))
          }
        }
        @ir.Inline::Emphasis(children) => {
          let sub = walk(children)
          if !sub.is_empty() {
            out.push(@ir.Inline::Emphasis(sub))
          }
        }
        @ir.Inline::Link(text~, url~) => {
          let sub = walk(text)
          if !sub.is_empty() {
            out.push(@ir.Inline::Link(text=sub, url~))
          }
        }
      }
    }
    out
  }
  walk(inlines)
}

///|
fn drop_inlines_prefix_chars(
  inlines : Array[@ir.Inline],
  drop_chars : Int32,
) -> Array[@ir.Inline] {
  let mut to_drop = drop_chars
  fn walk(items : Array[@ir.Inline]) -> Array[@ir.Inline] {
    let out : Array[@ir.Inline] = []
    for item in items {
      if to_drop <= 0 {
        out.push(item)
        continue
      }
      match item {
        @ir.Inline::Text(s) => {
          let cs = to_chars(s)
          let n = cs.length()
          if n <= to_drop {
            to_drop -= n
          } else {
            let sliced = chars_slice_to_string(cs, to_drop, n)
            if !sliced.is_empty() {
              out.push(@ir.Inline::Text(sliced))
            }
            to_drop = 0
          }
        }
        @ir.Inline::Code(s) => {
          let n = to_chars(s).length()
          if n <= to_drop {
            to_drop -= n
          } else {
            out.push(item)
            to_drop = 0
          }
        }
        @ir.Inline::AdrRef(id) => {
          let n = to_chars(id).length() + 4
          if n <= to_drop {
            to_drop -= n
          } else {
            out.push(item)
            to_drop = 0
          }
        }
        @ir.Inline::LabeledAdrRef(id~, label~) => {
          ignore(id)
          let n = to_chars(label).length()
          if n <= to_drop {
            to_drop -= n
          } else {
            out.push(item)
            to_drop = 0
          }
        }
        @ir.Inline::Strong(children) => {
          let sub = walk(children)
          if !sub.is_empty() {
            out.push(@ir.Inline::Strong(sub))
          }
        }
        @ir.Inline::Emphasis(children) => {
          let sub = walk(children)
          if !sub.is_empty() {
            out.push(@ir.Inline::Emphasis(sub))
          }
        }
        @ir.Inline::Link(text~, url~) => {
          let sub = walk(text)
          if !sub.is_empty() {
            out.push(@ir.Inline::Link(text=sub, url~))
          }
        }
      }
    }
    out
  }
  walk(inlines)
}

///|
fn trim_leading_ws_inlines(
  inlines : Array[@ir.Inline],
  start_idx : Int32,
) -> Array[@ir.Inline] {
  let out : Array[@ir.Inline] = []
  let len = inlines.length()
  let mut trimmed = false
  let mut i = start_idx
  while i < len {
    let item = inlines[i]
    if !trimmed {
      match item {
        @ir.Inline::Text(s) => {
          let t = trim_leading_ws(s)
          if !t.is_empty() {
            out.push(@ir.Inline::Text(t))
            trimmed = true
          }
        }
        _ => {
          out.push(item)
          trimmed = true
        }
      }
    } else {
      out.push(item)
    }
    i += 1
  }
  out
}

///|
fn trim_inlines_edges(inlines : Array[@ir.Inline]) -> Array[@ir.Inline] {
  let chars = to_chars(inlines_to_plain_text(inlines))
  let len = chars.length()
  let mut start = 0
  while start < len && is_ws(chars[start]) {
    start += 1
  }
  let mut end = len
  while end > start && is_ws(chars[end - 1]) {
    end -= 1
  }
  if start == 0 && end == len {
    inlines
  } else {
    let prefix = take_inlines_prefix_chars(inlines, end)
    if start == 0 {
      prefix
    } else {
      drop_inlines_prefix_chars(prefix, start)
    }
  }
}

///|
fn find_matching_close_paren(chars : Array[Char], open_idx : Int32) -> Int32? {
  let len = chars.length()
  if open_idx < 0 || open_idx >= len {
    return None
  }
  let open_ch = chars[open_idx]
  let close_ch = if open_ch == '（' {
    '）'
  } else if open_ch == '(' {
    ')'
  } else {
    return None
  }
  let mut depth : Int32 = 1
  let mut i = open_idx + 1
  while i < len {
    let ch = chars[i]
    if ch == open_ch {
      depth += 1
    } else if ch == close_ch {
      depth -= 1
      if depth == 0 {
        return Some(i)
      }
    }
    i += 1
  }
  None
}

///|
fn find_matching_open_paren(chars : Array[Char], close_idx : Int32) -> Int32? {
  if close_idx < 0 || close_idx >= chars.length() {
    return None
  }
  let close_ch = chars[close_idx]
  let open_ch = if close_ch == '）' {
    '（'
  } else if close_ch == ')' {
    '('
  } else {
    return None
  }
  let mut depth : Int32 = 1
  let mut i = close_idx - 1
  while i >= 0 {
    let ch = chars[i]
    if ch == close_ch {
      depth += 1
    } else if ch == open_ch {
      depth -= 1
      if depth == 0 {
        return Some(i)
      }
    }
    i -= 1
  }
  None
}

///|
/// Returns the character at `(start_i, start_c)` inside `inlines` (stepping over
/// empty `Text("")` nodes only, never skipping whitespace) and the next cursor,
/// or `None` when a non-`Text` inline or end-of-array is reached.
fn peek_text_char(
  inlines : Array[@ir.Inline],
  start_i : Int32,
  start_c : Int32,
) -> (Char, Int32, Int32)? {
  let len = inlines.length()
  let mut i = start_i
  let mut c = start_c
  while i < len {
    match inlines[i] {
      @ir.Inline::Text(s) => {
        let cs = to_chars(s)
        let c_len = cs.length()
        if c < c_len {
          let ch = cs[c]
          let next_c = c + 1
          if next_c < c_len {
            return Some((ch, i, next_c))
          } else {
            return Some((ch, i + 1, 0))
          }
        }
        i += 1
        c = 0
      }
      _ => return None
    }
  }
  None
}

///|
/// Splits a list item that begins with a bold lead into `(key, lead, rest)`.
pub fn split_lead(item : @ir.ListItem) -> LeadSplit? {
  let inlines = item.inlines
  let len = inlines.length()
  let mut idx : Int32 = 0
  while idx < len {
    match inlines[idx] {
      @ir.Inline::Text(s) if trim_ws(s).is_empty() => idx += 1
      _ => break
    }
  }
  if idx >= len {
    return None
  }
  let strong_children = match inlines[idx] {
    @ir.Inline::Strong(children) => children
    _ => return None
  }
  let raw_plain = inlines_to_plain_text(strong_children)
  let raw_chars = to_chars(raw_plain)
  let raw_len = raw_chars.length()
  let mut lead_start : Int32 = 0
  while lead_start < raw_len && is_ws(raw_chars[lead_start]) {
    lead_start += 1
  }
  let mut lead_end = raw_len
  while lead_end > lead_start && is_ws(raw_chars[lead_end - 1]) {
    lead_end -= 1
  }
  if lead_start >= lead_end {
    return None
  }

  // Form (a): Strong plain text ends with exactly one of `。` `：` `:` `.`.
  if lead_end - lead_start >= 2 && is_lead_delim(raw_chars[lead_end - 1]) {
    let mut key_end = lead_end - 1
    while key_end > lead_start && is_ws(raw_chars[key_end - 1]) {
      key_end -= 1
    }
    if key_end > lead_start &&
      !is_lead_delim(raw_chars[key_end - 1]) &&
      can_cut_inlines_at(strong_children, key_end) {
      let key = chars_slice_to_string(raw_chars, lead_start, key_end)
      let trimmed_prefix = take_inlines_prefix_chars(strong_children, key_end)
      let lead = if lead_start == 0 {
        trimmed_prefix
      } else {
        drop_inlines_prefix_chars(trimmed_prefix, lead_start)
      }
      let rest = trim_leading_ws_inlines(inlines, idx + 1)
      return Some({ key, lead, rest, })
    }
  }

  let key = chars_slice_to_string(raw_chars, lead_start, lead_end)
  let clean_lead = trim_inlines_edges(strong_children)

  // Form (b) & Form (e): inspect the inlines immediately following the Strong.
  if idx + 1 < len {
    // Form (b): first char of immediately following Text is a single delimiter.
    match inlines[idx + 1] {
      @ir.Inline::Text(after_text) => {
        let cs = to_chars(after_text)
        let c_len = cs.length()
        if c_len >= 1 &&
          is_lead_delim(cs[0]) &&
          !(c_len >= 2 && is_lead_delim(cs[1])) {
          let after_delim = trim_leading_ws(chars_slice_to_string(cs, 1, c_len))
          let rest : Array[@ir.Inline] = []
          if !after_delim.is_empty() {
            rest.push(@ir.Inline::Text(after_delim))
            let mut k = idx + 2
            while k < len {
              rest.push(inlines[k])
              k += 1
            }
          } else {
            for r in trim_leading_ws_inlines(inlines, idx + 2) {
              rest.push(r)
            }
          }
          return Some({ key, lead: clean_lead, rest, })
        }
      }
      _ => ()
    }

    // Form (e): parenthetical group (possibly spanning inline Code/etc.)
    // followed immediately by a single `：` or `:`. The parenthetical stays at
    // the start of `rest` so `verdict_of` can inspect it.
    let mut p_i = idx + 1
    let mut p_c : Int32 = 0
    while p_i < len {
      match inlines[p_i] {
        @ir.Inline::Text(s) => {
          let cs = to_chars(s)
          let c_len = cs.length()
          while p_c < c_len && is_ws(cs[p_c]) {
            p_c += 1
          }
          if p_c < c_len {
            break
          }
          p_i += 1
          p_c = 0
        }
        _ => break
      }
    }
    if p_i < len {
      match inlines[p_i] {
        @ir.Inline::Text(open_text) => {
          let open_cs = to_chars(open_text)
          if p_c < open_cs.length() &&
            (open_cs[p_c] == '（' || open_cs[p_c] == '(') {
            let open_ch = open_cs[p_c]
            let close_ch = if open_ch == '（' { '）' } else { ')' }
            let mut depth : Int32 = 1
            let mut has_inner = false
            let mut cur_i = p_i
            let mut cur_c = p_c + 1
            if cur_c >= open_cs.length() {
              cur_i += 1
              cur_c = 0
            }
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
                      has_inner = true
                    } else if tc == close_ch {
                      depth -= 1
                      if depth > 0 {
                        has_inner = true
                      }
                    } else {
                      has_inner = true
                    }
                  }
                  if depth > 0 || cur_c >= t_len {
                    cur_i += 1
                    cur_c = 0
                  }
                }
                // Non-Text inlines (Code, Link, AdrRef, etc.) are opaque inside
                // the parenthetical so parentheses inside code cannot close it.
                _ => {
                  has_inner = true
                  cur_i += 1
                  cur_c = 0
                }
              }
            }
            if depth == 0 && has_inner {
              match peek_text_char(inlines, cur_i, cur_c) {
                Some((delim_ch, next_i, next_c)) if is_colon_delim(delim_ch) => {
                  let is_double = match
                    peek_text_char(inlines, next_i, next_c) {
                    Some((after_ch, _, _)) => is_colon_delim(after_ch)
                    None => false
                  }
                  if !is_double {
                    let rest : Array[@ir.Inline] = []
                    if p_c == 0 {
                      rest.push(inlines[p_i])
                    } else {
                      rest.push(
                        @ir.Inline::Text(
                          chars_slice_to_string(open_cs, p_c, open_cs.length()),
                        ),
                      )
                    }
                    let mut k = p_i + 1
                    while k < len {
                      rest.push(inlines[k])
                      k += 1
                    }
                    return Some({ key, lead: clean_lead, rest, })
                  }
                }
                _ => ()
              }
            }
          }
        }
        _ => ()
      }
    }
  }

  // Form (c): only the Strong (ignoring whitespace-only Text) and >= 1 child block.
  if !item.children.is_empty() {
    let mut only_ws_after = true
    let mut k = idx + 1
    while k < len {
      match inlines[k] {
        @ir.Inline::Text(s) if trim_ws(s).is_empty() => k += 1
        _ => {
          only_ws_after = false
          break
        }
      }
    }
    if only_ws_after {
      return Some({ key, lead: clean_lead, rest: [], })
    }
  }

  None
}

///|
fn is_verdict_reason_delim(ch : Char) -> Bool {
  ch == '。' || ch == '．' || ch == '.' || ch == '：' || ch == ':'
}

///|
fn classify_verdict_word(word : String) -> Verdict {
  match word {
    "棄却" | "不採用" | "却下" | "rejected" | "Rejected" =>
      Verdict::Rejected
    "採用" | "adopted" | "Adopted" | "chosen" | "Chosen" => Verdict::Adopted
    _ => Verdict::Unmarked
  }
}

///|
fn classify_verdict_inner(inner : String) -> Verdict {
  let chars = to_chars(inner)
  let len = chars.length()
  let mut last_sep : Int32 = -1
  let mut i : Int32 = 0
  while i < len {
    if chars[i] == '・' {
      last_sep = i
    }
    i += 1
  }
  let last_tok = trim_ws(chars_slice_to_string(chars, last_sep + 1, len))
  classify_verdict_word(last_tok)
}

///|
/// Extracts an explicit adoption or rejection marker from the end of `lead`,
/// the start of `rest` (form e), or a verdict-word reason prefix on `rest`
/// (leaving `rest` unchanged in the reason-prefix form).
pub fn verdict_of(
  lead : Array[@ir.Inline],
  rest : Array[@ir.Inline],
) -> (Verdict, Array[@ir.Inline], Array[@ir.Inline]) {
  // Check trailing parenthetical at the end of `lead`.
  let lead_chars = to_chars(inlines_to_plain_text(lead))
  let mut lead_end = lead_chars.length()
  while lead_end > 0 && is_ws(lead_chars[lead_end - 1]) {
    lead_end -= 1
  }
  if lead_end >= 3 &&
    (lead_chars[lead_end - 1] == '）' || lead_chars[lead_end - 1] == ')') {
    match find_matching_open_paren(lead_chars, lead_end - 1) {
      Some(open_pos) if can_cut_inlines_at(lead, open_pos) => {
        let inner = chars_slice_to_string(
          lead_chars,
          open_pos + 1,
          lead_end - 1,
        )
        let verdict = classify_verdict_inner(inner)
        if verdict != Verdict::Unmarked {
          let mut cut = open_pos
          while cut > 0 &&
                is_ws(lead_chars[cut - 1]) &&
                can_cut_inlines_at(lead, cut - 1) {
            cut -= 1
          }
          return (verdict, take_inlines_prefix_chars(lead, cut), rest)
        }
      }
      _ => ()
    }
  }

  // Check leading parenthetical at the start of `rest` (form e).
  let rest_chars = to_chars(inlines_to_plain_text(rest))
  let rest_len = rest_chars.length()
  let mut rest_start : Int32 = 0
  while rest_start < rest_len && is_ws(rest_chars[rest_start]) {
    rest_start += 1
  }
  if rest_start < rest_len &&
    (rest_chars[rest_start] == '（' || rest_chars[rest_start] == '(') {
    match find_matching_close_paren(rest_chars, rest_start) {
      Some(close_pos) if close_pos > rest_start + 1 &&
        can_cut_inlines_at(rest, close_pos + 1) => {
        let inner = chars_slice_to_string(rest_chars, rest_start + 1, close_pos)
        let verdict = classify_verdict_inner(inner)
        if verdict != Verdict::Unmarked {
          let mut drop_to = close_pos + 1
          if drop_to < rest_len &&
            is_colon_delim(rest_chars[drop_to]) &&
            can_cut_inlines_at(rest, drop_to + 1) {
            drop_to += 1
          }
          while drop_to < rest_len &&
                is_ws(rest_chars[drop_to]) &&
                can_cut_inlines_at(rest, drop_to + 1) {
            drop_to += 1
          }
          return (verdict, lead, drop_inlines_prefix_chars(rest, drop_to))
        }
      }
      _ => ()
    }
  }

  // Check reason-prefix form at the start of `rest` (keeping `rest` verbatim).
  let mut delim_pos = rest_start
  while delim_pos < rest_len &&
        !is_verdict_reason_delim(rest_chars[delim_pos]) &&
        !is_ws(rest_chars[delim_pos]) {
    delim_pos += 1
  }
  if delim_pos > rest_start &&
    delim_pos < rest_len &&
    is_verdict_reason_delim(rest_chars[delim_pos]) {
    let prefix = chars_slice_to_string(rest_chars, rest_start, delim_pos)
    let verdict = classify_verdict_word(prefix)
    if verdict != Verdict::Unmarked {
      return (verdict, lead, rest)
    }
  }

  (Verdict::Unmarked, lead, rest)
}
