///|
priv struct LocatedChar {
  ch : Char
  line : Int32
  col : Int32
}

///|
const MAX_INLINE_DEPTH : Int32 = 32

///|
fn is_ascii_digit(ch : Char) -> Bool {
  ch >= '0' && ch <= '9'
}

///|
fn is_ascii_alpha(ch : Char) -> Bool {
  (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z')
}

///|
fn is_ascii_alnum(ch : Char) -> Bool {
  is_ascii_alpha(ch) || is_ascii_digit(ch)
}

///|
fn is_ascii_ws(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r'
}

///|
fn is_ascii_punct(ch : Char) -> Bool {
  let code = ch.to_int()
  (code >= 0x21 && code <= 0x2f) ||
  (code >= 0x3a && code <= 0x40) ||
  (code >= 0x5b && code <= 0x60) ||
  (code >= 0x7b && code <= 0x7e)
}

///|
fn is_underscore_word_char(ch : Char) -> Bool {
  is_ascii_alnum(ch) || ch == '_'
}

///|
fn string_to_located(
  text : String,
  line : Int32,
  base_col : Int32,
) -> Array[LocatedChar] {
  let raw_chars : Array[Char] = []
  for ch in text {
    raw_chars.push(ch)
  }
  let out : Array[LocatedChar] = []
  let mut cur_line = line
  let mut cur_col = base_col
  let len = raw_chars.length()
  let mut i = 0
  while i < len {
    let ch = raw_chars[i]
    if ch == '\r' {
      if i + 1 < len && raw_chars[i + 1] == '\n' {
        out.push({ ch: '\n', line: cur_line, col: cur_col, })
        cur_line += 1
        cur_col = 1
        i += 2
      } else {
        out.push({ ch: '\n', line: cur_line, col: cur_col, })
        cur_line += 1
        cur_col = 1
        i += 1
      }
    } else if ch == '\n' {
      out.push({ ch: '\n', line: cur_line, col: cur_col, })
      cur_line += 1
      cur_col = 1
      i += 1
    } else {
      out.push({ ch, line: cur_line, col: cur_col, })
      cur_col += 1
      i += 1
    }
  }
  out
}

///|
fn slice_to_string(
  chars : Array[LocatedChar],
  start : Int32,
  end : Int32,
) -> String {
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    buf.write_char(chars[i].ch)
    i += 1
  }
  buf.to_string()
}

///|
fn flush_text(buf : StringBuilder, out : Array[@ir.Inline]) -> Unit {
  if !buf.is_empty() {
    let text = buf.to_string()
    buf.reset()
    out.push(@ir.Inline::Text(text))
  }
}

///|
/// Linear-time precomputed jump tables for inline Markdown delimiters.
priv struct InlineIndex {
  next_same_backtick : Array[Int32]
  matching_url_paren : Array[Int32]
  matching_bracket : Array[Int32]
}

///|
fn count_run(
  chars : Array[LocatedChar],
  pos : Int32,
  end : Int32,
  ch : Char,
) -> Int32 {
  let mut j = pos
  while j < end && chars[j].ch == ch {
    j += 1
  }
  j - pos
}

///|
/// Precomputes O(1)-lookup backtick, URL-paren, and bracket jump tables in
/// linear time so pathological unmatched delimiters never degrade to O(N^2).
fn build_inline_index(chars : Array[LocatedChar]) -> InlineIndex {
  let len = chars.length()

  // Pass 1: next maximal backtick run of identical length.
  let next_same_backtick = Array::make(len, -1)
  let tick_runs : Array[(Int32, Int32)] = []
  let mut p = 0
  while p < len {
    if chars[p].ch == '`' {
      let run_len = count_run(chars, p, len, '`')
      tick_runs.push((p, run_len))
      p += run_len
    } else {
      p += 1
    }
  }
  let last_tick_for_len : Map[Int32, Int32] = Map([])
  let mut r = tick_runs.length() - 1
  while r >= 0 {
    let (pos, run_len) = tick_runs[r]
    match last_tick_for_len.get(run_len) {
      Some(next_pos) => next_same_backtick[pos] = next_pos
      None => ()
    }
    // If an opening run starts with an escaped backtick (`\``), parsing resumes
    // at `pos + 1` with remaining length `run_len - 1`.
    if run_len >= 2 && pos > 0 && chars[pos - 1].ch == '\\' {
      match last_tick_for_len.get(run_len - 1) {
        Some(next_pos) => next_same_backtick[pos + 1] = next_pos
        None => ()
      }
    }
    last_tick_for_len[run_len] = pos
    r -= 1
  }

  // Pass 2: balanced closing `)` for every `(` on the same line (URLs).
  let matching_url_paren = Array::make(len, -1)
  let paren_stack : Array[Int32] = []
  let mut q = 0
  while q < len {
    let ch = chars[q].ch
    if ch == '\n' {
      paren_stack.clear()
      q += 1
    } else if ch == '\\' &&
      q + 1 < len &&
      (
        chars[q + 1].ch == '(' ||
        chars[q + 1].ch == ')' ||
        chars[q + 1].ch == '\\'
      ) {
      q += 2
    } else if ch == '(' {
      paren_stack.push(q)
      q += 1
    } else if ch == ')' {
      match paren_stack.pop() {
        Some(open_pos) => matching_url_paren[open_pos] = q
        None => ()
      }
      q += 1
    } else {
      q += 1
    }
  }

  // Pass 3: balanced closing `]` for every `[`, respecting escapes and code spans.
  let matching_bracket = Array::make(len, -1)
  let bracket_stack : Array[Int32] = []
  let mut b = 0
  while b < len {
    let ch = chars[b].ch
    if ch == '\\' && b + 1 < len && is_ascii_punct(chars[b + 1].ch) {
      b += 2
      continue
    }
    if ch == '`' {
      let tick_len = count_run(chars, b, len, '`')
      let close_pos = next_same_backtick[b]
      if close_pos >= 0 {
        b = close_pos + tick_len
      } else {
        b += tick_len
      }
      continue
    }
    if ch == '[' {
      bracket_stack.push(b)
      b += 1
    } else if ch == ']' {
      match bracket_stack.pop() {
        Some(open_pos) => matching_bracket[open_pos] = b
        None => ()
      }
      b += 1
    } else {
      b += 1
    }
  }

  { next_same_backtick, matching_url_paren, matching_bracket, }
}

///|
/// O(1) lookup for the closing backtick run matching the opener at `open_pos`.
fn find_closing_backticks(
  index : InlineIndex,
  open_pos : Int32,
  end : Int32,
) -> Int32? {
  let close_pos = index.next_same_backtick[open_pos]
  if close_pos >= 0 && close_pos < end {
    Some(close_pos)
  } else {
    None
  }
}

///|
fn build_code_span_content(
  chars : Array[LocatedChar],
  start : Int32,
  end : Int32,
) -> String {
  let len = end - start
  if len == 0 {
    return ""
  }
  let normalized : Array[Char] = []
  let mut all_spaces = true
  let mut i = start
  while i < end {
    let ch = if chars[i].ch == '\n' { ' ' } else { chars[i].ch }
    if ch != ' ' {
      all_spaces = false
    }
    normalized.push(ch)
    i += 1
  }
  let mut s_idx = 0
  let mut e_idx = normalized.length()
  if e_idx >= 2 &&
    !all_spaces &&
    normalized[0] == ' ' &&
    normalized[e_idx - 1] == ' ' {
    s_idx = 1
    e_idx -= 1
  }
  let buf = StringBuilder()
  let mut k = s_idx
  while k < e_idx {
    buf.write_char(normalized[k])
    k += 1
  }
  buf.to_string()
}

///|
fn clamp_id_width(id_width : Int32) -> Int32 {
  if id_width < 1 || id_width > 12 {
    6
  } else {
    id_width
  }
}

///|
priv enum WikilinkKind {
  Ref(id~ : String, display~ : String)
  InvalidRef
  Literal
}

///|
fn trim_located_bounds(
  chars : Array[LocatedChar],
  start : Int32,
  end : Int32,
) -> (Int32, Int32) {
  let mut s = start
  while s < end && chars[s].ch.is_whitespace() {
    s += 1
  }
  let mut e = end
  while e > s && chars[e - 1].ch.is_whitespace() {
    e -= 1
  }
  (s, e)
}

///|
fn classify_wikilink(
  chars : Array[LocatedChar],
  inner_start : Int32,
  inner_end : Int32,
  id_width : Int32,
  lenient_refs : Bool,
) -> WikilinkKind {
  if !lenient_refs {
    let inner_len = inner_end - inner_start
    if inner_len == id_width {
      let mut k = inner_start
      while k < inner_end {
        if !is_ascii_digit(chars[k].ch) {
          return WikilinkKind::InvalidRef
        }
        k += 1
      }
      let id = slice_to_string(chars, inner_start, inner_end)
      return WikilinkKind::Ref(id~, display=id)
    }
    return WikilinkKind::InvalidRef
  }
  let mut pipe_pos : Int32 = -1
  let mut p = inner_start
  while p < inner_end {
    if chars[p].ch == '|' {
      pipe_pos = p
      break
    }
    p += 1
  }
  let (raw_t_start, raw_t_end, raw_l_start, raw_l_end) = if pipe_pos >= 0 {
    (inner_start, pipe_pos, pipe_pos + 1, inner_end)
  } else {
    (inner_start, inner_end, inner_end, inner_end)
  }
  let (t_start, t_end) = trim_located_bounds(chars, raw_t_start, raw_t_end)
  let (l_start, l_end) = trim_located_bounds(chars, raw_l_start, raw_l_end)
  // Strip any `#section` anchor only when checking the target shape.
  let mut hash_pos : Int32 = -1
  let mut h = t_start
  while h < t_end {
    if chars[h].ch == '#' {
      hash_pos = h
      break
    }
    h += 1
  }
  let judge_raw_end = if hash_pos >= 0 { hash_pos } else { t_end }
  let (j_start, j_end) = trim_located_bounds(chars, t_start, judge_raw_end)
  let mut d_start = j_start
  if j_end - j_start >= 3 &&
    (chars[j_start].ch == 'a' || chars[j_start].ch == 'A') &&
    (chars[j_start + 1].ch == 'd' || chars[j_start + 1].ch == 'D') &&
    (chars[j_start + 2].ch == 'r' || chars[j_start + 2].ch == 'R') {
    d_start = j_start + 3
    if d_start < j_end && chars[d_start].ch == '-' {
      d_start += 1
    }
  }
  let digit_count = j_end - d_start
  if digit_count > 0 {
    let mut all_digits = true
    let mut k = d_start
    while k < j_end {
      if !is_ascii_digit(chars[k].ch) {
        all_digits = false
        break
      }
      k += 1
    }
    if all_digits {
      if digit_count == id_width {
        let id = slice_to_string(chars, d_start, j_end)
        let display = if l_start < l_end {
          slice_to_string(chars, l_start, l_end)
        } else {
          slice_to_string(chars, t_start, t_end)
        }
        return WikilinkKind::Ref(id~, display~)
      } else if digit_count >= 3 {
        return WikilinkKind::InvalidRef
      }
    }
  }
  WikilinkKind::Literal
}

///|
/// Checks if `chars[i..]` is a closed `[[...]]` DocDag wikilink token and
/// classifies it. Returns `Some((close_end, kind))` where `close_end` is the
/// index immediately after `]]`.
fn match_wikilink(
  chars : Array[LocatedChar],
  i : Int32,
  end : Int32,
  id_width : Int32,
  lenient_refs : Bool,
) -> (Int32, WikilinkKind)? {
  if i + 3 >= end || chars[i].ch != '[' || chars[i + 1].ch != '[' {
    return None
  }
  let mut j = i + 2
  while j < end {
    let ch = chars[j].ch
    if ch == ']' && j + 1 < end && chars[j + 1].ch == ']' {
      return Some(
        (j + 2, classify_wikilink(chars, i + 2, j, id_width, lenient_refs)),
      )
    }
    if ch == '[' || ch == ']' || ch == '\n' || ch == '`' {
      return None
    }
    j += 1
  }
  None
}

///|
/// O(1) lookup for the balanced closing `)` of a link URL starting at `open_paren`.
fn find_closing_url_paren(
  index : InlineIndex,
  open_paren : Int32,
  end : Int32,
) -> Int32? {
  let close_paren = index.matching_url_paren[open_paren]
  if close_paren >= 0 && close_paren < end {
    Some(close_paren)
  } else {
    None
  }
}

///|
/// O(1) lookup attempting to match `[label](url)` starting at `i`.
/// Returns `Some((close_bracket, close_paren))` on success.
fn match_link(
  chars : Array[LocatedChar],
  index : InlineIndex,
  i : Int32,
  end : Int32,
) -> (Int32, Int32)? {
  if i >= end || chars[i].ch != '[' {
    return None
  }
  let close_bracket = index.matching_bracket[i]
  if close_bracket < 0 ||
    close_bracket >= end ||
    close_bracket + 1 >= end ||
    chars[close_bracket + 1].ch != '(' {
    return None
  }
  match find_closing_url_paren(index, close_bracket + 1, end) {
    Some(close_paren) => Some((close_bracket, close_paren))
    None => None
  }
}

///|
fn can_open_delim(
  chars : Array[LocatedChar],
  start : Int32,
  end : Int32,
  run_start : Int32,
  run_end : Int32,
  marker : Char,
) -> Bool {
  if run_end >= end || is_ascii_ws(chars[run_end].ch) {
    return false
  }
  if marker == '_' &&
    run_start > start &&
    is_underscore_word_char(chars[run_start - 1].ch) {
    return false
  }
  true
}

///|
fn can_close_delim(
  chars : Array[LocatedChar],
  start : Int32,
  end : Int32,
  run_start : Int32,
  run_end : Int32,
  marker : Char,
) -> Bool {
  if run_start <= start || is_ascii_ws(chars[run_start - 1].ch) {
    return false
  }
  if marker == '_' &&
    run_end < end &&
    is_underscore_word_char(chars[run_end].ch) {
    return false
  }
  true
}

///|
/// Finds a matching closing delimiter of width `width` (`1`, `2`, or `3`) for
/// `marker` (`'*'` or `'_'`) starting at `content_start` (immediately after the
/// opening delimiter). Returns `Some((close_start, after_close))`.
fn find_closing_delim(
  chars : Array[LocatedChar],
  index : InlineIndex,
  start : Int32,
  end : Int32,
  content_start : Int32,
  width : Int32,
  marker : Char,
) -> (Int32, Int32)? {
  let mut j = content_start
  let mut in_double = false
  let mut single_count = 0
  while j < end {
    let ch = chars[j].ch
    if ch == '\\' && j + 1 < end && is_ascii_punct(chars[j + 1].ch) {
      j += 2
      continue
    }
    if ch == '`' {
      let tick_len = count_run(chars, j, end, '`')
      match find_closing_backticks(index, j, end) {
        Some(close_pos) => j = close_pos + tick_len
        None => j += tick_len
      }
      continue
    }
    if ch == ']' && j + 1 < end && chars[j + 1].ch == '(' {
      match find_closing_url_paren(index, j + 1, end) {
        Some(close_paren) => {
          j = close_paren + 1
          continue
        }
        None => {
          j += 1
          continue
        }
      }
    }
    if ch == marker {
      let run_len = count_run(chars, j, end, marker)
      let run_end = j + run_len
      let closable = j > content_start &&
        can_close_delim(chars, start, end, j, run_end, marker)
      if width == 3 {
        if run_len >= 3 && closable {
          return Some((run_end - 3, run_end))
        }
      } else if width == 2 {
        if run_len == 1 {
          single_count += 1
        } else if run_len == 2 && closable {
          return Some((j, run_end))
        } else if run_len >= 3 && closable {
          if (single_count & 1) == 1 {
            return Some((run_end - 2, run_end))
          } else {
            return Some((j, j + 2))
          }
        }
      } else if run_len == 1 {
        if closable {
          return Some((j, run_end))
        }
      } else if run_len == 2 {
        if in_double && closable {
          in_double = false
        } else if !in_double &&
          can_open_delim(chars, start, end, j, run_end, marker) {
          in_double = true
        }
      } else if run_len >= 3 && closable {
        if in_double {
          return Some((run_end - 1, run_end))
        } else {
          return Some((j, j + 1))
        }
      }
      j = run_end
    } else {
      j += 1
    }
  }
  None
}

///|
/// Peeks at the length of the first closable run of `marker` after `from`
/// (skipping code spans, escapes, and link URLs).
fn peek_first_closing_run_len(
  chars : Array[LocatedChar],
  index : InlineIndex,
  start : Int32,
  end : Int32,
  from : Int32,
  marker : Char,
) -> Int32 {
  let mut j = from
  while j < end {
    let ch = chars[j].ch
    if ch == '\\' && j + 1 < end && is_ascii_punct(chars[j + 1].ch) {
      j += 2
      continue
    }
    if ch == '`' {
      let tick_len = count_run(chars, j, end, '`')
      match find_closing_backticks(index, j, end) {
        Some(close_pos) => j = close_pos + tick_len
        None => j += tick_len
      }
      continue
    }
    if ch == ']' && j + 1 < end && chars[j + 1].ch == '(' {
      match find_closing_url_paren(index, j + 1, end) {
        Some(close_paren) => {
          j = close_paren + 1
          continue
        }
        None => {
          j += 1
          continue
        }
      }
    }
    if ch == marker {
      let run_len = count_run(chars, j, end, marker)
      let run_end = j + run_len
      if j > from && can_close_delim(chars, start, end, j, run_end, marker) {
        return run_len
      }
      j = run_end
    } else {
      j += 1
    }
  }
  0
}

///|
fn parse_inlines_located(
  chars : Array[LocatedChar],
  index : InlineIndex,
  start : Int32,
  end : Int32,
  depth : Int32,
  allow_links : Bool,
  refs : Array[String],
  invalid_refs : Array[InvalidAdrRef],
  literal_refs : Array[String],
  id_width : Int32,
  lenient_refs : Bool,
) -> Array[@ir.Inline] {
  let out : Array[@ir.Inline] = []
  let text_buf = StringBuilder()
  let mut last_close_bracket : Int32 = -1
  let mut last_close_paren : Int32 = -1
  let mut last_star : Int32 = -1
  let mut last_under : Int32 = -1
  let mut scan_idx = start
  while scan_idx < end {
    let sc = chars[scan_idx].ch
    if sc == ']' {
      last_close_bracket = scan_idx
    } else if sc == ')' {
      last_close_paren = scan_idx
    } else if sc == '*' {
      last_star = scan_idx
    } else if sc == '_' {
      last_under = scan_idx
    }
    scan_idx += 1
  }
  let mut dead_star1 = false
  let mut dead_star2 = false
  let mut dead_star3 = false
  let mut dead_under1 = false
  let mut dead_under2 = false
  let mut dead_under3 = false
  let mut i = start
  while i < end {
    let ch = chars[i].ch
    // 1. Backslash escape for ASCII punctuation.
    if ch == '\\' && i + 1 < end && is_ascii_punct(chars[i + 1].ch) {
      text_buf.write_char(chars[i + 1].ch)
      i += 2
      continue
    }
    // 2. Inline code spans (highest precedence; protects all inner syntax).
    if ch == '`' {
      let tick_len = count_run(chars, i, end, '`')
      match find_closing_backticks(index, i, end) {
        Some(close_pos) => {
          flush_text(text_buf, out)
          let code = build_code_span_content(chars, i + tick_len, close_pos)
          out.push(@ir.Inline::Code(code))
          i = close_pos + tick_len
          continue
        }
        None => ()
      }
      let mut k = 0
      while k < tick_len {
        text_buf.write_char('`')
        k += 1
      }
      i += tick_len
      continue
    }
    // 3. DocDag wikilinks `[[...]]` (checked before `[label](url)`).
    if ch == '[' &&
      i + 1 < end &&
      chars[i + 1].ch == '[' &&
      i + 3 <= last_close_bracket {
      match match_wikilink(chars, i, end, id_width, lenient_refs) {
        Some((close_end, WikilinkKind::Ref(id~, display~))) => {
          flush_text(text_buf, out)
          refs.push(id)
          if display == id {
            out.push(@ir.Inline::AdrRef(id))
          } else {
            out.push(@ir.Inline::LabeledAdrRef(id~, label=display))
          }
          i = close_end
          continue
        }
        Some((close_end, WikilinkKind::InvalidRef)) => {
          let raw = slice_to_string(chars, i, close_end)
          invalid_refs.push({
            raw,
            span: { line: chars[i].line, col: chars[i].col, },
          })
          text_buf.write_string(raw)
          i = close_end
          continue
        }
        Some((close_end, WikilinkKind::Literal)) => {
          let raw = slice_to_string(chars, i, close_end)
          literal_refs.push(raw)
          text_buf.write_string(raw)
          i = close_end
          continue
        }
        None => ()
      }
    }
    // 4. Links `[label](url)` with balanced parentheses and formatted label.
    if ch == '[' &&
      allow_links &&
      depth < MAX_INLINE_DEPTH &&
      i < last_close_bracket &&
      i < last_close_paren {
      match match_link(chars, index, i, end) {
        Some((close_bracket, close_paren)) => {
          flush_text(text_buf, out)
          let url = slice_to_string(chars, close_bracket + 2, close_paren)
          let label = parse_inlines_located(
            chars,
            index,
            i + 1,
            close_bracket,
            depth + 1,
            false,
            refs,
            invalid_refs,
            literal_refs,
            id_width,
            lenient_refs,
          )
          out.push(@ir.Inline::Link(text=label, url~))
          i = close_paren + 1
          continue
        }
        None => ()
      }
    }
    // 5. Strong (`**`/`__`) and Emphasis (`*`/`_`), preserving snake_case.
    if (ch == '*' || ch == '_') && depth < MAX_INLINE_DEPTH {
      let run_len = count_run(chars, i, end, ch)
      let run_end = i + run_len
      let last_marker = if ch == '*' { last_star } else { last_under }
      if run_len <= 3 &&
        run_end <= last_marker &&
        can_open_delim(chars, start, end, i, run_end, ch) {
        if run_len == 3 {
          let is_dead3 = if ch == '*' { dead_star3 } else { dead_under3 }
          let match3 = if is_dead3 {
            None
          } else {
            let res = find_closing_delim(
              chars, index, start, end, run_end, 3, ch,
            )
            if res is None {
              if ch == '*' {
                dead_star3 = true
              } else {
                dead_under3 = true
              }
            }
            res
          }
          match match3 {
            Some((close_start, after_close)) => {
              flush_text(text_buf, out)
              let inner = parse_inlines_located(
                chars,
                index,
                run_end,
                close_start,
                depth + 1,
                allow_links,
                refs,
                invalid_refs,
                literal_refs,
                id_width,
                lenient_refs,
              )
              out.push(@ir.Inline::Strong([@ir.Inline::Emphasis(inner)]))
              i = after_close
              continue
            }
            None => {
              let is_dead1 = if ch == '*' { dead_star1 } else { dead_under1 }
              let is_dead2 = if ch == '*' { dead_star2 } else { dead_under2 }
              let mut matched = false
              if !is_dead1 && !is_dead2 {
                let first_close = peek_first_closing_run_len(
                  chars, index, start, end, run_end, ch,
                )
                if first_close == 0 {
                  if ch == '*' {
                    dead_star1 = true
                    dead_star2 = true
                  } else {
                    dead_under1 = true
                    dead_under2 = true
                  }
                } else if first_close == 2 {
                  match
                    find_closing_delim(chars, index, start, end, i + 1, 1, ch) {
                    Some((close_start, after_close)) => {
                      flush_text(text_buf, out)
                      let inner = parse_inlines_located(
                        chars,
                        index,
                        i + 1,
                        close_start,
                        depth + 1,
                        allow_links,
                        refs,
                        invalid_refs,
                        literal_refs,
                        id_width,
                        lenient_refs,
                      )
                      out.push(@ir.Inline::Emphasis(inner))
                      i = after_close
                      matched = true
                    }
                    None =>
                      if ch == '*' {
                        dead_star1 = true
                      } else {
                        dead_under1 = true
                      }
                  }
                }
              }
              if !matched {
                let is_dead2_now = if ch == '*' {
                  dead_star2
                } else {
                  dead_under2
                }
                if !is_dead2_now {
                  match
                    find_closing_delim(chars, index, start, end, i + 2, 2, ch) {
                    Some((close_start, after_close)) => {
                      flush_text(text_buf, out)
                      let inner = parse_inlines_located(
                        chars,
                        index,
                        i + 2,
                        close_start,
                        depth + 1,
                        allow_links,
                        refs,
                        invalid_refs,
                        literal_refs,
                        id_width,
                        lenient_refs,
                      )
                      out.push(@ir.Inline::Strong(inner))
                      i = after_close
                      matched = true
                    }
                    None =>
                      if ch == '*' {
                        dead_star2 = true
                      } else {
                        dead_under2 = true
                      }
                  }
                }
              }
              if !matched {
                let is_dead1_now = if ch == '*' {
                  dead_star1
                } else {
                  dead_under1
                }
                if !is_dead1_now {
                  match
                    find_closing_delim(chars, index, start, end, i + 1, 1, ch) {
                    Some((close_start, after_close)) => {
                      flush_text(text_buf, out)
                      let inner = parse_inlines_located(
                        chars,
                        index,
                        i + 1,
                        close_start,
                        depth + 1,
                        allow_links,
                        refs,
                        invalid_refs,
                        literal_refs,
                        id_width,
                        lenient_refs,
                      )
                      out.push(@ir.Inline::Emphasis(inner))
                      i = after_close
                      matched = true
                    }
                    None =>
                      if ch == '*' {
                        dead_star1 = true
                      } else {
                        dead_under1 = true
                      }
                  }
                }
              }
              if matched {
                continue
              }
            }
          }
        } else if run_len == 2 {
          let is_dead2 = if ch == '*' { dead_star2 } else { dead_under2 }
          if !is_dead2 {
            match find_closing_delim(chars, index, start, end, run_end, 2, ch) {
              Some((close_start, after_close)) => {
                flush_text(text_buf, out)
                let inner = parse_inlines_located(
                  chars,
                  index,
                  run_end,
                  close_start,
                  depth + 1,
                  allow_links,
                  refs,
                  invalid_refs,
                  literal_refs,
                  id_width,
                  lenient_refs,
                )
                out.push(@ir.Inline::Strong(inner))
                i = after_close
                continue
              }
              None =>
                if ch == '*' {
                  dead_star2 = true
                } else {
                  dead_under2 = true
                }
            }
          }
        } else {
          let is_dead1 = if ch == '*' { dead_star1 } else { dead_under1 }
          if !is_dead1 {
            match find_closing_delim(chars, index, start, end, run_end, 1, ch) {
              Some((close_start, after_close)) => {
                flush_text(text_buf, out)
                let inner = parse_inlines_located(
                  chars,
                  index,
                  run_end,
                  close_start,
                  depth + 1,
                  allow_links,
                  refs,
                  invalid_refs,
                  literal_refs,
                  id_width,
                  lenient_refs,
                )
                out.push(@ir.Inline::Emphasis(inner))
                i = after_close
                continue
              }
              None =>
                if ch == '*' {
                  dead_star1 = true
                } else {
                  dead_under1 = true
                }
            }
          }
        }
      }
      // Unmatched delimiter run (or run_len > 3): emit verbatim as text.
      let mut k = 0
      while k < run_len {
        text_buf.write_char(ch)
        k += 1
      }
      i = run_end
      continue
    }
    // 6. Plain character (including raw HTML `<...>` kept strictly verbatim).
    text_buf.write_char(ch)
    i += 1
  }
  flush_text(text_buf, out)
  out
}

///|
fn parse_inlines_root(
  chars : Array[LocatedChar],
  refs : Array[String],
  invalid_refs : Array[InvalidAdrRef],
  literal_refs : Array[String],
  id_width : Int32,
  lenient_refs : Bool,
) -> Array[@ir.Inline] {
  if chars.is_empty() {
    return []
  }
  let index = build_inline_index(chars)
  parse_inlines_located(
    chars,
    index,
    0,
    chars.length(),
    0,
    true,
    refs,
    invalid_refs,
    literal_refs,
    id_width,
    lenient_refs,
  )
}

///|
/// Parses inline Markdown constructs and DocDag `[[...]]` references of exact
/// width `id_width` (defaults to `6`; values outside `1..=12` clamp to `6`).
pub fn parse_inlines(
  text : String,
  line~ : Int32 = 1,
  base_col~ : Int32 = 1,
  id_width~ : Int32 = 6,
  lenient_refs~ : Bool = false,
) -> (Array[@ir.Inline], Array[String], Array[InvalidAdrRef]) {
  let effective_width = clamp_id_width(id_width)
  let chars = string_to_located(text, line, base_col)
  let refs : Array[String] = []
  let invalid_refs : Array[InvalidAdrRef] = []
  let literal_refs : Array[String] = []
  let inlines = parse_inlines_root(
    chars, refs, invalid_refs, literal_refs, effective_width, lenient_refs,
  )
  (inlines, refs, invalid_refs)
}
