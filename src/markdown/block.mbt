///|
fn split_normalized_lines(body : String) -> Array[Array[Char]] {
  let raw : Array[Char] = []
  for ch in body {
    raw.push(ch)
  }
  let lines : Array[Array[Char]] = []
  let len = raw.length()
  if len == 0 {
    return lines
  }
  let mut cur : Array[Char] = []
  let mut i = 0
  while i < len {
    let ch = raw[i]
    if ch == '\r' {
      lines.push(cur)
      cur = []
      if i + 1 < len && raw[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
    } else if ch == '\n' {
      lines.push(cur)
      cur = []
      i += 1
    } else {
      cur.push(ch)
      i += 1
    }
  }
  if !cur.is_empty() {
    lines.push(cur)
  }
  lines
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
fn is_blank_line(chars : Array[Char]) -> Bool {
  for ch in chars {
    if ch != ' ' && ch != '\t' {
      return false
    }
  }
  true
}

///|
/// Returns `(visual_indent, first_non_ws_idx)` where `' '` counts as 1 and
/// `'\t'` counts as 4.
fn leading_indent(chars : Array[Char]) -> (Int32, Int32) {
  let mut indent = 0
  let mut i = 0
  let len = chars.length()
  while i < len {
    let ch = chars[i]
    if ch == ' ' {
      indent += 1
      i += 1
    } else if ch == '\t' {
      indent += 4
      i += 1
    } else {
      break
    }
  }
  (indent, i)
}

///|
fn trim_chars_bounds(chars : Array[Char]) -> (Int32, Int32) {
  let len = chars.length()
  let mut s = 0
  while s < len && (chars[s] == ' ' || chars[s] == '\t') {
    s += 1
  }
  let mut e = len
  while e > s && (chars[e - 1] == ' ' || chars[e - 1] == '\t') {
    e -= 1
  }
  (s, e)
}

///|
fn slice_to_located(
  chars : Array[Char],
  start : Int32,
  end : Int32,
  line_num : Int32,
) -> Array[LocatedChar] {
  let out : Array[LocatedChar] = []
  let mut i = start
  while i < end {
    out.push({ ch: chars[i], line: line_num, col: i + 1, })
    i += 1
  }
  out
}

///|
fn trim_located_ws(chars : Array[LocatedChar]) -> Array[LocatedChar] {
  let len = chars.length()
  let mut s = 0
  while s < len && (chars[s].ch == ' ' || chars[s].ch == '\t') {
    s += 1
  }
  let mut e = len
  while e > s && (chars[e - 1].ch == ' ' || chars[e - 1].ch == '\t') {
    e -= 1
  }
  let out : Array[LocatedChar] = []
  let mut i = s
  while i < e {
    out.push(chars[i])
    i += 1
  }
  out
}

///|
fn join_located_lines(lines : Array[Array[LocatedChar]]) -> Array[LocatedChar] {
  let out : Array[LocatedChar] = []
  for idx, seg in lines {
    if idx > 0 && !out.is_empty() && !seg.is_empty() {
      let last = out[out.length() - 1]
      out.push({ ch: ' ', line: last.line, col: last.col + 1, })
    }
    for lc in seg {
      out.push(lc)
    }
  }
  out
}

///|
const MAX_LIST_DEPTH : Int32 = 32

///|
priv struct BlockParseState {
  mut unclosed_fence : @ir.Span?
  refs : Array[String]
  invalid_refs : Array[InvalidAdrRef]
  literal_refs : Array[String]
  id_width : Int32
  lenient_refs : Bool
}

///|
/// Attempts to match a fenced code block opening (3+ `` ` `` or `~` with up to
/// `max_indent` leading visual indent). Returns
/// `Some((fence_char, fence_len, open_indent, open_pos, info))`.
fn parse_fence_open_with_max_indent(
  chars : Array[Char],
  max_indent : Int32,
) -> (Char, Int32, Int32, Int32, String)? {
  let (indent, pos) = leading_indent(chars)
  let len = chars.length()
  if indent > max_indent || pos >= len {
    return None
  }
  let marker = chars[pos]
  if marker != '`' && marker != '~' {
    return None
  }
  let mut j = pos
  while j < len && chars[j] == marker {
    j += 1
  }
  let fence_len = j - pos
  if fence_len < 3 {
    return None
  }
  if marker == '`' {
    let mut k = j
    while k < len {
      if chars[k] == '`' {
        return None
      }
      k += 1
    }
  }
  let mut info_s = j
  while info_s < len && (chars[info_s] == ' ' || chars[info_s] == '\t') {
    info_s += 1
  }
  let mut info_e = len
  while info_e > info_s &&
        (chars[info_e - 1] == ' ' || chars[info_e - 1] == '\t') {
    info_e -= 1
  }
  let info = chars_slice_to_string(chars, info_s, info_e)
  Some((marker, fence_len, indent, pos, info))
}

///|
/// Attempts to match a top-level fenced code block opening (up to 3 spaces).
fn parse_fence_open(
  chars : Array[Char],
) -> (Char, Int32, Int32, Int32, String)? {
  parse_fence_open_with_max_indent(chars, 3)
}

///|
fn is_fence_close_with_max_indent(
  chars : Array[Char],
  fence_char : Char,
  open_len : Int32,
  max_indent : Int32,
) -> Bool {
  let (indent, pos) = leading_indent(chars)
  let len = chars.length()
  if indent > max_indent || pos >= len || chars[pos] != fence_char {
    return false
  }
  let mut j = pos
  while j < len && chars[j] == fence_char {
    j += 1
  }
  if j - pos < open_len {
    return false
  }
  while j < len {
    if chars[j] != ' ' && chars[j] != '\t' {
      return false
    }
    j += 1
  }
  true
}

///|
fn parse_fenced_block(
  lines : Array[Array[Char]],
  start_idx : Int32,
  base_line : Int32,
  fence_char : Char,
  fence_len : Int32,
  open_indent : Int32,
  open_pos : Int32,
  info : String,
  max_close_indent : Int32,
  state : BlockParseState,
) -> (RawBlock, Int32) {
  let total = lines.length()
  let line_num = base_line + start_idx
  let fence_span : @ir.Span = { line: line_num, col: open_pos + 1, }
  let content_span : @ir.Span = { line: line_num + 1, col: 1, }
  let is_ev = info == "ev-compare" ||
    info == "ev-tree" ||
    info == "ev-flow" ||
    info == "ev-metrics"
  let body_buf = StringBuilder()
  let mut first_content = true
  let mut closed = false
  let mut i = start_idx + 1
  while i < total {
    if is_fence_close_with_max_indent(
        lines[i],
        fence_char,
        fence_len,
        max_close_indent,
      ) {
      closed = true
      i += 1
      break
    }
    if !first_content {
      body_buf.write_char('\n')
    }
    if is_ev {
      // Preserve raw source indentation for `ev-*` YAML blocks so `@yaml.parse_yaml`
      // computes exact 1-based source columns with `content_span.col == 1`.
      body_buf.write_string(
        chars_slice_to_string(lines[i], 0, lines[i].length()),
      )
    } else {
      body_buf.write_string(strip_up_to_spaces(lines[i], open_indent))
    }
    first_content = false
    i += 1
  }
  if !closed && state.unclosed_fence is None {
    state.unclosed_fence = Some(fence_span)
  }
  let code_body = body_buf.to_string()
  let block = if info == "ev-compare" {
    RawBlock::EvCompareRaw(body=code_body, content_span~, fence_span~)
  } else if info == "ev-tree" {
    RawBlock::EvTreeRaw(body=code_body, content_span~, fence_span~)
  } else if info == "ev-flow" {
    RawBlock::EvFlowRaw(body=code_body, content_span~, fence_span~)
  } else if info == "ev-metrics" {
    RawBlock::EvMetricsRaw(body=code_body, content_span~, fence_span~)
  } else {
    RawBlock::CodeBlock(lang=info, code=code_body, span=fence_span)
  }
  (block, i)
}

///|
fn strip_up_to_spaces(chars : Array[Char], max_spaces : Int32) -> String {
  let len = chars.length()
  let mut i = 0
  let mut removed = 0
  while i < len && removed < max_spaces && chars[i] == ' ' {
    i += 1
    removed += 1
  }
  chars_slice_to_string(chars, i, len)
}

///|
/// Attempts to match an ATX heading (`#{1,6}` followed by space/tab or EOL)
/// with up to `max_indent` leading visual indent.
/// Returns `Some((level, raw_text, content_start_idx, content_end_idx, open_pos))`.
fn parse_atx_heading_with_max_indent(
  chars : Array[Char],
  max_indent : Int32,
) -> (Int32, String, Int32, Int32, Int32)? {
  let (indent, pos) = leading_indent(chars)
  let len = chars.length()
  if indent > max_indent || pos >= len || chars[pos] != '#' {
    return None
  }
  let mut j = pos
  while j < len && chars[j] == '#' {
    j += 1
  }
  let level = j - pos
  if level < 1 || level > 6 {
    return None
  }
  if j < len && chars[j] != ' ' && chars[j] != '\t' {
    return None
  }
  let mut content_s = j
  while content_s < len && (chars[content_s] == ' ' || chars[content_s] == '\t') {
    content_s += 1
  }
  let mut content_e = len
  while content_e > content_s &&
        (chars[content_e - 1] == ' ' || chars[content_e - 1] == '\t') {
    content_e -= 1
  }
  // Strip optional closing `#` run preceded by whitespace (or whole content).
  if content_e > content_s && chars[content_e - 1] == '#' {
    let mut k = content_e
    while k > content_s && chars[k - 1] == '#' {
      k -= 1
    }
    if k == content_s {
      content_e = content_s
    } else if chars[k - 1] == ' ' || chars[k - 1] == '\t' {
      let mut trimmed = k
      while trimmed > content_s &&
            (chars[trimmed - 1] == ' ' || chars[trimmed - 1] == '\t') {
        trimmed -= 1
      }
      content_e = trimmed
    }
  }
  let raw_text = chars_slice_to_string(chars, content_s, content_e)
  Some((level, raw_text, content_s, content_e, pos))
}

///|
/// Attempts to match a top-level ATX heading (up to 3 spaces).
fn parse_atx_heading(
  chars : Array[Char],
) -> (Int32, String, Int32, Int32, Int32)? {
  parse_atx_heading_with_max_indent(chars, 3)
}

///|
fn is_thematic_break(chars : Array[Char], pos : Int32) -> Bool {
  let len = chars.length()
  if pos >= len {
    return false
  }
  let ch = chars[pos]
  if ch != '-' && ch != '*' && ch != '_' {
    return false
  }
  let mut count = 0
  let mut i = pos
  while i < len {
    let c = chars[i]
    if c == ch {
      count += 1
    } else if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  count >= 3
}

///|
/// Matches a bullet list marker (`- `, `* `, `+ `).
/// Returns `Some((visual_indent, marker_pos, content_start_idx, item_content_indent))`.
fn parse_bullet_marker(chars : Array[Char]) -> (Int32, Int32, Int32, Int32)? {
  let (indent, pos) = leading_indent(chars)
  let len = chars.length()
  if pos + 1 >= len {
    return None
  }
  let marker = chars[pos]
  if marker != '-' && marker != '*' && marker != '+' {
    return None
  }
  if chars[pos + 1] != ' ' && chars[pos + 1] != '\t' {
    return None
  }
  if is_thematic_break(chars, pos) {
    return None
  }
  let mut content_s = pos + 1
  let mut ws_width = 0
  while content_s < len && (chars[content_s] == ' ' || chars[content_s] == '\t') {
    if chars[content_s] == '\t' {
      ws_width += 4
    } else {
      ws_width += 1
    }
    content_s += 1
  }
  let marker_end_indent = indent + 1
  let item_content_indent = if content_s >= len || ws_width >= 5 {
    marker_end_indent + 1
  } else {
    marker_end_indent + ws_width
  }
  Some((indent, pos, content_s, item_content_indent))
}

///|
/// Matches an ordered list marker (`<1..9 digits>. `).
/// Returns `Some((visual_indent, marker_pos, content_start_idx, item_content_indent))`.
fn parse_ordered_marker(chars : Array[Char]) -> (Int32, Int32, Int32, Int32)? {
  let (indent, pos) = leading_indent(chars)
  let len = chars.length()
  let mut j = pos
  while j < len && is_ascii_digit(chars[j]) {
    j += 1
  }
  let digit_count = j - pos
  if digit_count < 1 || digit_count > 9 {
    return None
  }
  if j + 1 >= len || chars[j] != '.' {
    return None
  }
  if chars[j + 1] != ' ' && chars[j + 1] != '\t' {
    return None
  }
  let mut content_s = j + 1
  let mut ws_width = 0
  while content_s < len && (chars[content_s] == ' ' || chars[content_s] == '\t') {
    if chars[content_s] == '\t' {
      ws_width += 4
    } else {
      ws_width += 1
    }
    content_s += 1
  }
  let marker_width = j + 1 - pos
  let marker_end_indent = indent + marker_width
  let item_content_indent = if content_s >= len || ws_width >= 5 {
    marker_end_indent + 1
  } else {
    marker_end_indent + ws_width
  }
  Some((indent, pos, content_s, item_content_indent))
}

///|
fn find_closing_backticks_raw(
  chars : Array[Char],
  from : Int32,
  end : Int32,
  tick_len : Int32,
) -> Int32? {
  let mut j = from
  while j < end {
    if chars[j] == '`' {
      let mut k = j
      while k < end && chars[k] == '`' {
        k += 1
      }
      let run = k - j
      if run == tick_len {
        return Some(j)
      }
      j = k
    } else {
      j += 1
    }
  }
  None
}

///|
/// Splits a GFM pipe table row into trimmed cell character streams while
/// preserving pipes inside inline code spans and unescaping `\|` outside code.
fn split_table_row(
  chars : Array[Char],
  line_num : Int32,
) -> Array[Array[LocatedChar]]? {
  let (trim_s, trim_e) = trim_chars_bounds(chars)
  if trim_s >= trim_e {
    return None
  }
  let mut i = trim_s
  let mut has_pipe = false
  if chars[i] == '|' {
    has_pipe = true
    i += 1
  }
  let cells : Array[Array[LocatedChar]] = []
  let mut cur : Array[LocatedChar] = []
  let mut ended_with_pipe = false
  let dead_tick_lens : Map[Int32, Bool] = Map([])
  while i < trim_e {
    let ch = chars[i]
    if ch == '\\' && i + 1 < trim_e {
      let next = chars[i + 1]
      if next == '|' {
        cur.push({ ch: '|', line: line_num, col: i + 1, })
        i += 2
        continue
      }
      if next == '\\' {
        cur.push({ ch: '\\', line: line_num, col: i + 1, })
        cur.push({ ch: '\\', line: line_num, col: i + 2, })
        i += 2
        continue
      }
    }
    if ch == '`' {
      let mut k = i
      while k < trim_e && chars[k] == '`' {
        k += 1
      }
      let tick_len = k - i
      let close_opt = if dead_tick_lens.contains(tick_len) {
        None
      } else {
        let res = find_closing_backticks_raw(chars, k, trim_e, tick_len)
        if res is None {
          dead_tick_lens[tick_len] = true
        }
        res
      }
      match close_opt {
        Some(close_pos) => {
          let span_end = close_pos + tick_len
          let mut p = i
          while p < span_end {
            cur.push({ ch: chars[p], line: line_num, col: p + 1, })
            p += 1
          }
          i = span_end
          continue
        }
        None => {
          let mut p = i
          while p < k {
            cur.push({ ch: '`', line: line_num, col: p + 1, })
            p += 1
          }
          i = k
          continue
        }
      }
    }
    if ch == '|' {
      has_pipe = true
      cells.push(trim_located_ws(cur))
      cur = []
      i += 1
      if i == trim_e {
        ended_with_pipe = true
        break
      }
      continue
    }
    cur.push({ ch, line: line_num, col: i + 1, })
    i += 1
  }
  if !ended_with_pipe && has_pipe {
    cells.push(trim_located_ws(cur))
  }
  if !has_pipe || cells.is_empty() {
    return None
  }
  Some(cells)
}

///|
fn is_delimiter_cell(cell : Array[LocatedChar]) -> Bool {
  let len = cell.length()
  if len == 0 {
    return false
  }
  let mut s = 0
  let mut e = len
  if cell[s].ch == ':' {
    s += 1
  }
  if e > s && cell[e - 1].ch == ':' {
    e -= 1
  }
  if e <= s {
    return false
  }
  let mut i = s
  while i < e {
    if cell[i].ch != '-' {
      return false
    }
    i += 1
  }
  true
}

///|
fn is_potential_delimiter_line(chars : Array[Char]) -> Bool {
  let mut has_pipe = false
  let mut has_dash = false
  for ch in chars {
    if ch == '|' {
      has_pipe = true
    } else if ch == '-' {
      has_dash = true
    } else if ch != ' ' && ch != '\t' && ch != ':' {
      return false
    }
  }
  has_pipe && has_dash
}

///|
fn try_match_table_header_with_indent(
  lines : Array[Array[Char]],
  idx : Int32,
  base_line : Int32,
  min_indent : Int32,
  max_indent : Int32,
) -> Array[Array[LocatedChar]]? {
  if idx + 1 >= lines.length() {
    return None
  }
  let header_line = lines[idx]
  let delim_line = lines[idx + 1]
  if is_blank_line(header_line) || !is_potential_delimiter_line(delim_line) {
    return None
  }
  let (h_indent, _) = leading_indent(header_line)
  let (d_indent, _) = leading_indent(delim_line)
  if h_indent < min_indent ||
    h_indent > max_indent ||
    d_indent < min_indent ||
    d_indent > max_indent {
    return None
  }
  if parse_atx_heading_with_max_indent(header_line, max_indent) is Some(_) {
    return None
  }
  match split_table_row(header_line, base_line + idx) {
    None => None
    Some(header_cells) =>
      match split_table_row(delim_line, base_line + idx + 1) {
        None => None
        Some(delim_cells) => {
          if delim_cells.length() != header_cells.length() {
            return None
          }
          for cell in delim_cells {
            if !is_delimiter_cell(cell) {
              return None
            }
          }
          Some(header_cells)
        }
      }
  }
}

///|
fn try_match_table_header(
  lines : Array[Array[Char]],
  idx : Int32,
  base_line : Int32,
) -> Array[Array[LocatedChar]]? {
  try_match_table_header_with_indent(lines, idx, base_line, 0, 3)
}

///|
fn parse_table_block(
  lines : Array[Array[Char]],
  start_idx : Int32,
  base_line : Int32,
  header_cells : Array[Array[LocatedChar]],
  min_indent : Int32,
  max_indent : Int32,
  state : BlockParseState,
) -> (RawBlock, Int32) {
  let total = lines.length()
  let (_, table_pos) = leading_indent(lines[start_idx])
  let col_count = header_cells.length()
  let headers : Array[Array[@ir.Inline]] = []
  for cell in header_cells {
    headers.push(
      parse_inlines_root(
        cell,
        state.refs,
        state.invalid_refs,
        state.literal_refs,
        state.id_width,
        state.lenient_refs,
      ),
    )
  }
  let rows : Array[Array[Array[@ir.Inline]]] = []
  let table_span : @ir.Span = {
    line: base_line + start_idx,
    col: table_pos + 1,
  }
  let mut i = start_idx + 2
  while i < total {
    let row_chars = lines[i]
    if is_blank_line(row_chars) {
      break
    }
    let (row_indent, _) = leading_indent(row_chars)
    if row_indent < min_indent ||
      parse_fence_open_with_max_indent(row_chars, max_indent) is Some(_) ||
      parse_atx_heading_with_max_indent(row_chars, max_indent) is Some(_) {
      break
    }
    match parse_bullet_marker(row_chars) {
      Some((indent, _, _, _)) if indent <= max_indent => break
      _ => ()
    }
    match parse_ordered_marker(row_chars) {
      Some((indent, _, _, _)) if indent <= max_indent => break
      _ => ()
    }
    match split_table_row(row_chars, base_line + i) {
      None => break
      Some(raw_cells) => {
        let row : Array[Array[@ir.Inline]] = []
        let mut c = 0
        while c < col_count {
          if c < raw_cells.length() {
            let cell = raw_cells[c]
            row.push(
              parse_inlines_root(
                cell,
                state.refs,
                state.invalid_refs,
                state.literal_refs,
                state.id_width,
                state.lenient_refs,
              ),
            )
          } else {
            row.push([])
          }
          c += 1
        }
        rows.push(row)
        i += 1
      }
    }
  }
  (RawBlock::Table(headers~, rows~, span=table_span), i)
}

///|
fn starts_top_level_block(
  lines : Array[Array[Char]],
  idx : Int32,
  base_line : Int32,
) -> Bool {
  let chars = lines[idx]
  if is_blank_line(chars) {
    return true
  }
  if parse_fence_open(chars) is Some(_) {
    return true
  }
  if parse_atx_heading(chars) is Some(_) {
    return true
  }
  match parse_bullet_marker(chars) {
    Some((indent, _, _, _)) => if indent <= 3 { return true }
    None => ()
  }
  match parse_ordered_marker(chars) {
    Some((indent, _, _, _)) => if indent <= 3 { return true }
    None => ()
  }
  try_match_table_header(lines, idx, base_line) is Some(_)
}

///|
fn parse_list_block(
  lines : Array[Array[Char]],
  start_idx : Int32,
  base_line : Int32,
  is_ordered : Bool,
  base_indent : Int32,
  list_col : Int32,
  depth : Int32,
  state : BlockParseState,
) -> (RawBlock, Int32) {
  let items : Array[RawListItem] = []
  let mut cur_base_indent = base_indent
  let mut has_item = false
  let mut cur_inlines : Array[@ir.Inline] = []
  let mut cur_inlines_set = false
  let mut cur_children : Array[RawBlock] = []
  let mut cur_item_span : @ir.Span = {
    line: base_line + start_idx,
    col: list_col,
  }
  let mut cur_item_content_indent = base_indent + 2
  let mut cur_para_lines : Array[Array[LocatedChar]] = []
  let mut cur_para_span : @ir.Span = { line: base_line + start_idx, col: 1, }

  fn is_same_level(indent : Int32) -> Bool {
    if depth == 0 {
      indent <= cur_base_indent
    } else {
      indent == cur_base_indent
    }
  }

  fn flush_para() -> Unit {
    if cur_para_lines.is_empty() {
      return
    }
    let joined = join_located_lines(cur_para_lines)
    let parsed = parse_inlines_root(
      joined,
      state.refs,
      state.invalid_refs,
      state.literal_refs,
      state.id_width,
      state.lenient_refs,
    )
    if !cur_inlines_set && cur_children.is_empty() {
      cur_inlines = parsed
      cur_inlines_set = true
    } else {
      cur_children.push(RawBlock::Paragraph(inlines=parsed, span=cur_para_span))
    }
    cur_para_lines = []
  }

  fn flush_item() -> Unit {
    if has_item {
      flush_para()
      items.push({
        inlines: cur_inlines,
        children: cur_children,
        span: cur_item_span,
      })
      cur_inlines = []
      cur_inlines_set = false
      cur_children = []
      has_item = false
    }
  }

  fn try_parse_child_block(cand_idx : Int32) -> Int32? {
    let cand_chars = lines[cand_idx]
    let max_child_indent = cur_item_content_indent + 3
    match parse_fence_open_with_max_indent(cand_chars, max_child_indent) {
      Some((fc, fl, open_ind, open_pos, info)) => {
        flush_para()
        cur_inlines_set = true
        let (blk, next_i) = parse_fenced_block(
          lines, cand_idx, base_line, fc, fl, open_ind, open_pos, info, max_child_indent,
          state,
        )
        cur_children.push(blk)
        return Some(next_i)
      }
      None => ()
    }
    if depth < MAX_LIST_DEPTH {
      match parse_bullet_marker(cand_chars) {
        Some((sub_ind, sub_pos, _, _)) => {
          flush_para()
          cur_inlines_set = true
          let (sub_list, next_i) = parse_list_block(
            lines,
            cand_idx,
            base_line,
            false,
            sub_ind,
            sub_pos + 1,
            depth + 1,
            state,
          )
          cur_children.push(sub_list)
          return Some(next_i)
        }
        None => ()
      }
      match parse_ordered_marker(cand_chars) {
        Some((sub_ind, sub_pos, _, _)) => {
          flush_para()
          cur_inlines_set = true
          let (sub_list, next_i) = parse_list_block(
            lines,
            cand_idx,
            base_line,
            true,
            sub_ind,
            sub_pos + 1,
            depth + 1,
            state,
          )
          cur_children.push(sub_list)
          return Some(next_i)
        }
        None => ()
      }
    }
    match
      try_match_table_header_with_indent(
        lines, cand_idx, base_line, cur_item_content_indent, max_child_indent,
      ) {
      Some(header_cells) => {
        flush_para()
        cur_inlines_set = true
        let (table_blk, next_i) = parse_table_block(
          lines, cand_idx, base_line, header_cells, cur_item_content_indent, max_child_indent,
          state,
        )
        cur_children.push(table_blk)
        return Some(next_i)
      }
      None => ()
    }
    None
  }

  let total = lines.length()
  let mut i = start_idx
  while i < total {
    let chars = lines[i]
    let line_num = base_line + i
    if is_blank_line(chars) {
      let mut peek = i + 1
      while peek < total && is_blank_line(lines[peek]) {
        peek += 1
      }
      if peek >= total {
        i = peek
        break
      }
      let next_chars = lines[peek]
      let (next_indent, next_pos) = leading_indent(next_chars)
      let same_kind_next = if is_ordered {
        match parse_ordered_marker(next_chars) {
          Some((ind, _, _, _)) => is_same_level(ind)
          None => false
        }
      } else {
        match parse_bullet_marker(next_chars) {
          Some((ind, _, _, _)) => is_same_level(ind)
          None => false
        }
      }
      if same_kind_next {
        i = peek
        continue
      }
      if next_indent > cur_base_indent {
        flush_para()
        match try_parse_child_block(peek) {
          Some(next_i) => {
            i = next_i
            continue
          }
          None => ()
        }
        let (trim_s, trim_e) = trim_chars_bounds(next_chars)
        cur_para_span = { line: base_line + peek, col: next_pos + 1, }
        cur_para_lines = [
          slice_to_located(next_chars, trim_s, trim_e, base_line + peek),
        ]
        i = peek + 1
        continue
      }
      break
    }

    // Check for same-level list item marker.
    let same_marker = if is_ordered {
      parse_ordered_marker(chars)
    } else {
      parse_bullet_marker(chars)
    }
    match same_marker {
      Some((indent, marker_pos, content_s, content_indent)) if is_same_level(
          indent,
        ) => {
        flush_item()
        if depth == 0 && indent < cur_base_indent {
          cur_base_indent = indent
        }
        has_item = true
        cur_item_span = { line: line_num, col: marker_pos + 1, }
        cur_item_content_indent = content_indent
        let (_, trim_e) = trim_chars_bounds(chars)
        if content_s < trim_e {
          cur_para_span = { line: line_num, col: content_s + 1, }
          cur_para_lines = [
            slice_to_located(chars, content_s, trim_e, line_num),
          ]
        } else {
          cur_para_lines = []
        }
        i += 1
        continue
      }
      _ => ()
    }

    let (indent, first_pos) = leading_indent(chars)
    // Indented content belonging to the current list item.
    if indent > cur_base_indent {
      match try_parse_child_block(i) {
        Some(next_i) => {
          i = next_i
          continue
        }
        None => ()
      }
      let (trim_s, trim_e) = trim_chars_bounds(chars)
      if cur_para_lines.is_empty() {
        cur_para_span = { line: line_num, col: first_pos + 1, }
      }
      cur_para_lines.push(slice_to_located(chars, trim_s, trim_e, line_num))
      i += 1
      continue
    }

    // Any non-indented line that is not another item of the same list ends it.
    break
  }

  flush_item()
  let span : @ir.Span = { line: base_line + start_idx, col: list_col, }
  let block = if is_ordered {
    RawBlock::OrderedList(items~, span~)
  } else {
    RawBlock::BulletList(items~, span~)
  }
  (block, i)
}

///|
/// Parses an ADR Markdown body into structured blocks and DocDag references of
/// exact width `id_width` (defaults to `6`; values `< 1` clamp to `6`).
pub fn parse_markdown(
  body : String,
  base_line~ : Int32 = 1,
  id_width~ : Int32 = 6,
  lenient_refs~ : Bool = false,
) -> ParsedMarkdown {
  let lines = split_normalized_lines(body)
  let total = lines.length()
  let blocks : Array[RawBlock] = []
  let state : BlockParseState = {
    unclosed_fence: None,
    refs: [],
    invalid_refs: [],
    literal_refs: [],
    id_width: clamp_id_width(id_width),
    lenient_refs,
  }

  let mut i = 0
  while i < total {
    let chars = lines[i]
    let line_num = base_line + i
    if is_blank_line(chars) {
      i += 1
      continue
    }

    // 1. Fenced code block (`ev-compare`, `ev-tree`, `ev-flow`, `ev-metrics`, or generic CodeBlock).
    match parse_fence_open(chars) {
      Some((fence_char, fence_len, open_indent, open_pos, info)) => {
        let (blk, next_i) = parse_fenced_block(
          lines, i, base_line, fence_char, fence_len, open_indent, open_pos, info,
          3, state,
        )
        blocks.push(blk)
        i = next_i
        continue
      }
      None => ()
    }

    // 2. ATX Heading (H1-H6).
    match parse_atx_heading(chars) {
      Some((level, raw_text, content_s, content_e, open_pos)) => {
        let loc = slice_to_located(chars, content_s, content_e, line_num)
        let text = parse_inlines_root(
          loc,
          state.refs,
          state.invalid_refs,
          state.literal_refs,
          state.id_width,
          state.lenient_refs,
        )
        blocks.push(
          RawBlock::Heading(level~, text~, raw_text~, span={
            line: line_num,
            col: open_pos + 1,
          }),
        )
        i += 1
        continue
      }
      None => ()
    }

    // 3. Bullet List (`- `, `* `, `+ `).
    match parse_bullet_marker(chars) {
      Some((indent, marker_pos, _, _)) if indent <= 3 => {
        let (list_block, next_i) = parse_list_block(
          lines,
          i,
          base_line,
          false,
          indent,
          marker_pos + 1,
          0,
          state,
        )
        blocks.push(list_block)
        i = next_i
        continue
      }
      _ => ()
    }

    // 4. Ordered List (`1. `, `2. `, ...).
    match parse_ordered_marker(chars) {
      Some((indent, marker_pos, _, _)) if indent <= 3 => {
        let (list_block, next_i) = parse_list_block(
          lines,
          i,
          base_line,
          true,
          indent,
          marker_pos + 1,
          0,
          state,
        )
        blocks.push(list_block)
        i = next_i
        continue
      }
      _ => ()
    }

    // 5. GFM Pipe Table.
    match try_match_table_header(lines, i, base_line) {
      Some(header_cells) => {
        let (table_blk, next_i) = parse_table_block(
          lines, i, base_line, header_cells, 0, 3, state,
        )
        blocks.push(table_blk)
        i = next_i
        continue
      }
      None => ()
    }

    // 6. Paragraph (consecutive non-blank lines until another block starts).
    let (s0, e0) = trim_chars_bounds(chars)
    let para_span : @ir.Span = { line: line_num, col: s0 + 1, }
    let para_lines : Array[Array[LocatedChar]] = []
    para_lines.push(slice_to_located(chars, s0, e0, line_num))
    i += 1
    while i < total && !starts_top_level_block(lines, i, base_line) {
      let (s, e) = trim_chars_bounds(lines[i])
      para_lines.push(slice_to_located(lines[i], s, e, base_line + i))
      i += 1
    }
    let joined = join_located_lines(para_lines)
    let inlines = parse_inlines_root(
      joined,
      state.refs,
      state.invalid_refs,
      state.literal_refs,
      state.id_width,
      state.lenient_refs,
    )
    blocks.push(RawBlock::Paragraph(inlines~, span=para_span))
  }

  {
    blocks,
    adr_refs: dedup_sort_strings(state.refs),
    literal_refs: dedup_sort_strings(state.literal_refs),
    invalid_adr_refs: state.invalid_refs,
    unclosed_fence: state.unclosed_fence,
  }
}
