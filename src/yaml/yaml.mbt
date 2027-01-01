///|
const MAX_DEPTH : Int32 = 64

///|
#derive(Eq, Debug)
pub(all) struct YamlSpan {
  line : Int32
  col : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct YamlError {
  code : String
  span : YamlSpan
  message : String
}

///|
#derive(Eq, Debug)
pub(all) struct YamlKeyValue {
  key : String
  key_span : YamlSpan
  value : YamlValue
  value_span : YamlSpan
}

///|
#derive(Eq, Debug)
pub(all) enum YamlValue {
  Scalar(String)
  Sequence(Array[YamlNode])
  Mapping(Array[YamlKeyValue])
}

///|
#derive(Eq, Debug)
pub(all) struct YamlNode {
  value : YamlValue
  span : YamlSpan
}

///|
priv struct RawLine {
  line_no : Int32
  chars : Array[Char]
}

///|
priv struct Parser {
  lines : Array[RawLine]
  mut pos : Int32
  base_col : Int32
  errors : Array[YamlError]
  allow_flow_mappings : Bool
}

///|
fn split_lines(input : String, base_line : Int32) -> Array[RawLine] {
  let lines : Array[RawLine] = []
  let mut cur : Array[Char] = []
  let mut line_no = base_line
  let mut prev_cr = false
  for ch in input {
    if ch == '\r' {
      lines.push({ line_no, chars: cur, })
      cur = []
      line_no += 1
      prev_cr = true
    } else if ch == '\n' {
      if prev_cr {
        prev_cr = false
      } else {
        lines.push({ line_no, chars: cur, })
        cur = []
        line_no += 1
      }
    } else {
      prev_cr = false
      cur.push(ch)
    }
  }
  if cur.length() > 0 || lines.length() == 0 {
    lines.push({ line_no, chars: cur, })
  }
  lines
}

///|
fn is_ws(ch : Char) -> Bool {
  ch == ' ' || ch == '\t'
}

///|
fn skip_ws(chars : Array[Char], start : Int32) -> Int32 {
  let len = chars.length()
  let mut i = start
  while i < len && is_ws(chars[i]) {
    i += 1
  }
  i
}

///|
fn slice_chars(chars : Array[Char], start : Int32, end : Int32) -> String {
  let sb = StringBuilder()
  for i = start; i < end; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn is_doc_marker(chars : Array[Char], idx : Int32) -> Bool {
  let len = chars.length()
  if idx + 3 > len {
    return false
  }
  let c = chars[idx]
  let triple = (c == '-' && chars[idx + 1] == '-' && chars[idx + 2] == '-') ||
    (c == '.' && chars[idx + 1] == '.' && chars[idx + 2] == '.')
  triple && (idx + 3 == len || is_ws(chars[idx + 3]))
}

///|
fn is_seq_indicator(chars : Array[Char], idx : Int32) -> Bool {
  let len = chars.length()
  idx < len && chars[idx] == '-' && (idx + 1 >= len || is_ws(chars[idx + 1]))
}

///|
fn forbidden_indicator_msg(ch : Char) -> String? {
  match ch {
    '&' => Some("anchors ('&') are forbidden in strict YAML subset")
    '*' => Some("aliases ('*') are forbidden in strict YAML subset")
    '!' => Some("tags ('!') are forbidden in strict YAML subset")
    '|' => Some("block scalars ('|') are forbidden in strict YAML subset")
    '>' => Some("block scalars ('>') are forbidden in strict YAML subset")
    '{' => Some("flow mappings ('{') are forbidden in strict YAML subset")
    '%' => Some("directives ('%') are forbidden in strict YAML subset")
    _ => None
  }
}

///|
fn find_unquoted_colon(chars : Array[Char], start : Int32) -> Int32? {
  let len = chars.length()
  for i = start; i < len; i = i + 1 {
    let ch = chars[i]
    if ch == '#' && i > start && is_ws(chars[i - 1]) {
      return None
    }
    if ch == ':' && (i + 1 >= len || is_ws(chars[i + 1])) {
      return Some(i)
    }
  }
  None
}

///|
fn scan_quoted_end(chars : Array[Char], start : Int32) -> Int32? {
  let len = chars.length()
  let quote = chars[start]
  let mut i = start + 1
  while i < len {
    let ch = chars[i]
    if quote == '"' {
      if ch == '"' {
        return Some(i + 1)
      }
      if ch == '\\' {
        if i + 1 >= len {
          return None
        }
        i += 2
        continue
      }
    } else if ch == '\'' {
      if i + 1 < len && chars[i + 1] == '\'' {
        i += 2
        continue
      }
      return Some(i + 1)
    }
    i += 1
  }
  None
}

///|
fn is_mapping_start(chars : Array[Char], start : Int32) -> Bool {
  let len = chars.length()
  if start >= len {
    return false
  }
  let ch = chars[start]
  if ch == '[' || ch == '{' || forbidden_indicator_msg(ch) is Some(_) {
    return false
  }
  if ch == '"' || ch == '\'' {
    guard scan_quoted_end(chars, start) is Some(after) else { return false }
    let c = skip_ws(chars, after)
    c < len && chars[c] == ':' && (c + 1 >= len || is_ws(chars[c + 1]))
  } else {
    find_unquoted_colon(chars, start) is Some(_)
  }
}

///|
fn Parser::span(self : Parser, line_no : Int32, col_idx : Int32) -> YamlSpan {
  { line: line_no, col: self.base_col + col_idx, }
}

///|
fn Parser::push_err(
  self : Parser,
  code : String,
  line_no : Int32,
  col_idx : Int32,
  message : String,
) -> Unit {
  self.errors.push({ code, span: self.span(line_no, col_idx), message, })
}

///|
fn Parser::check_depth(
  self : Parser,
  next_depth : Int32,
  line_no : Int32,
  col_idx : Int32,
) -> Bool {
  if next_depth > MAX_DEPTH {
    self.push_err(
      "E_YAML_DEPTH_LIMIT", line_no, col_idx, "maximum nesting depth exceeded",
    )
    false
  } else {
    true
  }
}

///|
fn Parser::peek_active(self : Parser) -> (Int32, Int32)? {
  let total = self.lines.length()
  while self.pos < total {
    let line = self.lines[self.pos]
    let chars = line.chars
    let len = chars.length()
    let mut i = 0
    let mut bad = false
    while i < len {
      if chars[i] == ' ' {
        i += 1
      } else if chars[i] == '\t' {
        self.push_err(
          "E_YAML_TAB_INDENT",
          line.line_no,
          i,
          "tabs are forbidden for indentation",
        )
        bad = true
        break
      } else {
        break
      }
    }
    if bad || i >= len || chars[i] == '#' {
      self.pos += 1
      continue
    }
    if is_doc_marker(chars, i) {
      self.push_err(
        "E_YAML_FORBIDDEN_FEATURE",
        line.line_no,
        i,
        "multi-document markers ('---'/'...') are forbidden in strict YAML subset",
      )
      self.pos += 1
      continue
    }
    if i == 0 && chars[0] == '%' {
      self.push_err(
        "E_YAML_FORBIDDEN_FEATURE",
        line.line_no,
        0,
        "directives ('%') are forbidden in strict YAML subset",
      )
      self.pos += 1
      continue
    }
    return Some((self.pos, i))
  }
  None
}

///|
fn Parser::parse_quoted(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
) -> (String, Int32)? {
  let len = chars.length()
  let quote = chars[start]
  let sb = StringBuilder()
  let mut i = start + 1
  while i < len {
    let ch = chars[i]
    if quote == '"' {
      if ch == '"' {
        return Some((sb.to_string(), i + 1))
      }
      if ch == '\\' {
        if i + 1 >= len {
          self.push_err(
            "E_YAML_UNCLOSED_QUOTE", line_no, start, "unclosed double-quoted string",
          )
          return None
        }
        match chars[i + 1] {
          '"' => sb.write_char('"')
          '\\' => sb.write_char('\\')
          'n' => sb.write_char('\n')
          't' => sb.write_char('\t')
          'r' => sb.write_char('\r')
          '/' => sb.write_char('/')
          _ => {
            self.push_err(
              "E_YAML_INVALID_ESCAPE", line_no, i, "invalid escape sequence in double-quoted string",
            )
            return None
          }
        }
        i += 2
        continue
      }
    } else if ch == '\'' {
      if i + 1 < len && chars[i + 1] == '\'' {
        sb.write_char('\'')
        i += 2
        continue
      }
      return Some((sb.to_string(), i + 1))
    }
    sb.write_char(ch)
    i += 1
  }
  let msg = if quote == '"' {
    "unclosed double-quoted string"
  } else {
    "unclosed single-quoted string"
  }
  self.push_err("E_YAML_UNCLOSED_QUOTE", line_no, start, msg)
  None
}

///|
fn Parser::parse_plain_scalar(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
  in_flow : Bool,
) -> (String, Int32)? {
  let len = chars.length()
  if start >= len {
    return None
  }
  if forbidden_indicator_msg(chars[start]) is Some(msg) {
    self.push_err("E_YAML_FORBIDDEN_FEATURE", line_no, start, msg)
    return None
  }
  let mut raw_end = start
  while raw_end < len {
    let ch = chars[raw_end]
    if ch == '#' && raw_end > start && is_ws(chars[raw_end - 1]) {
      break
    }
    if in_flow {
      if ch == ',' || ch == ']' || (self.allow_flow_mappings && ch == '}') {
        break
      }
      if ch == '{' {
        if self.allow_flow_mappings {
          self.push_err(
            "E_YAML_SYNTAX", line_no, raw_end, "unexpected flow indicator in plain scalar",
          )
        } else {
          self.push_err(
            "E_YAML_FORBIDDEN_FEATURE", line_no, raw_end, "flow mappings ('{') are forbidden in strict YAML subset",
          )
        }
        return None
      }
      if ch == '}' || ch == '[' {
        self.push_err(
          "E_YAML_SYNTAX", line_no, raw_end, "unexpected flow indicator in plain scalar",
        )
        return None
      }
    }
    raw_end += 1
  }
  let mut trimmed_end = raw_end
  while trimmed_end > start && is_ws(chars[trimmed_end - 1]) {
    trimmed_end -= 1
  }
  for j = start; j < trimmed_end; j = j + 1 {
    if chars[j] == ':' && (j + 1 == trimmed_end || is_ws(chars[j + 1])) {
      self.push_err(
        "E_YAML_UNQUOTED_COLON", line_no, j, "unquoted ':' followed by whitespace or end of scalar must be quoted",
      )
      return None
    }
  }
  Some((slice_chars(chars, start, trimmed_end), raw_end))
}

///|
fn Parser::check_trailing(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  idx : Int32,
) -> Bool {
  let after = skip_ws(chars, idx)
  if after >= chars.length() || (after > idx && chars[after] == '#') {
    true
  } else {
    self.push_err(
      "E_YAML_SYNTAX", line_no, after, "unexpected trailing content on line",
    )
    false
  }
}

///|
fn Parser::parse_flow_value(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
  depth : Int32,
) -> (YamlNode, Int32)? {
  let ch = chars[start]
  if ch == '[' {
    self.parse_flow_sequence(line_no, chars, start, depth)
  } else if self.allow_flow_mappings && ch == '{' {
    self.parse_flow_mapping(line_no, chars, start, depth)
  } else {
    let scalar = if ch == '"' || ch == '\'' {
      self.parse_quoted(line_no, chars, start)
    } else {
      self.parse_plain_scalar(line_no, chars, start, true)
    }
    guard scalar is Some((s, end_i)) else { return None }
    Some(({ value: Scalar(s), span: self.span(line_no, start), }, end_i))
  }
}

///|
fn Parser::parse_flow_sequence(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
  depth : Int32,
) -> (YamlNode, Int32)? {
  let next_depth = depth + 1
  if !self.check_depth(next_depth, line_no, start) {
    return None
  }
  let len = chars.length()
  let mut i = skip_ws(chars, start + 1)
  if i >= len || (i > start + 1 && chars[i] == '#') {
    self.push_err(
      "E_YAML_UNCLOSED_SEQUENCE", line_no, start, "unclosed flow sequence '['",
    )
    return None
  }
  if chars[i] == ']' {
    return Some(
      ({ value: Sequence([]), span: self.span(line_no, start), }, i + 1),
    )
  }
  let items : Array[YamlNode] = []
  while true {
    if chars[i] == ',' ||
      chars[i] == ']' ||
      (self.allow_flow_mappings && chars[i] == '}') {
      self.push_err(
        "E_YAML_SYNTAX", line_no, i, "expected item in flow sequence",
      )
      return None
    }
    guard self.parse_flow_value(line_no, chars, i, next_depth)
      is Some((node, next_i)) else {
      return None
    }
    items.push(node)
    i = skip_ws(chars, next_i)
    if i >= len || (chars[i] == '#' && i > start && is_ws(chars[i - 1])) {
      self.push_err(
        "E_YAML_UNCLOSED_SEQUENCE", line_no, start, "unclosed flow sequence '['",
      )
      return None
    }
    if chars[i] == ']' {
      return Some(
        ({ value: Sequence(items), span: self.span(line_no, start), }, i + 1),
      )
    }
    if chars[i] == ',' {
      let after_comma = i + 1
      i = skip_ws(chars, after_comma)
      if i >= len || (i > after_comma && chars[i] == '#') {
        self.push_err(
          "E_YAML_UNCLOSED_SEQUENCE", line_no, start, "unclosed flow sequence '['",
        )
        return None
      }
      continue
    }
    self.push_err(
      "E_YAML_SYNTAX", line_no, i, "expected ',' or ']' in flow sequence",
    )
    return None
  }
  None
}

///|
fn Parser::parse_flow_key(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  map_start : Int32,
  key_start : Int32,
) -> (String, Int32)? {
  let len = chars.length()
  let ch = chars[key_start]
  if ch == '{' || ch == '[' {
    self.push_err(
      "E_YAML_SYNTAX", line_no, key_start, "unexpected flow indicator in mapping key",
    )
    return None
  }
  if forbidden_indicator_msg(ch) is Some(msg) {
    self.push_err("E_YAML_FORBIDDEN_FEATURE", line_no, key_start, msg)
    return None
  }
  if ch == '?' && (key_start + 1 >= len || is_ws(chars[key_start + 1])) {
    self.push_err(
      "E_YAML_FORBIDDEN_FEATURE", line_no, key_start, "explicit complex keys ('?') are forbidden in strict YAML subset",
    )
    return None
  }
  if ch == '"' || ch == '\'' {
    guard self.parse_quoted(line_no, chars, key_start) is Some((k, after_key)) else {
      return None
    }
    let c = skip_ws(chars, after_key)
    if c >= len || (c > after_key && chars[c] == '#') {
      self.push_err(
        "E_YAML_UNCLOSED_MAPPING", line_no, map_start, "unclosed flow mapping '{'",
      )
      return None
    }
    if chars[c] != ':' {
      self.push_err(
        "E_YAML_SYNTAX", line_no, c, "expected ':' after quoted mapping key",
      )
      return None
    }
    if c + 1 >= len {
      self.push_err(
        "E_YAML_UNCLOSED_MAPPING", line_no, map_start, "unclosed flow mapping '{'",
      )
      return None
    }
    if !is_ws(chars[c + 1]) {
      self.push_err(
        "E_YAML_SYNTAX", line_no, c, "expected whitespace after ':' in flow mapping",
      )
      return None
    }
    return Some((k, c))
  }
  // Scan character by character so parsing one line stays linear.
  let mut i = key_start
  let mut first_nospace_colon : Int32 = -1
  while i < len {
    let cur = chars[i]
    if cur == '#' && i > key_start && is_ws(chars[i - 1]) {
      self.push_err(
        "E_YAML_UNCLOSED_MAPPING", line_no, map_start, "unclosed flow mapping '{'",
      )
      return None
    }
    if cur == ':' {
      if i + 1 >= len || is_ws(chars[i + 1]) {
        let mut key_end = i
        while key_end > key_start && is_ws(chars[key_end - 1]) {
          key_end -= 1
        }
        if key_end == key_start {
          self.push_err(
            "E_YAML_SYNTAX", line_no, key_start, "empty mapping key",
          )
          return None
        }
        if chars[key_end - 1] == ':' {
          self.push_err(
            "E_YAML_UNQUOTED_COLON",
            line_no,
            key_end - 1,
            "unquoted mapping key ending with ':' must be quoted",
          )
          return None
        }
        let k = slice_chars(chars, key_start, key_end)
        if k == "<<" {
          self.push_err(
            "E_YAML_FORBIDDEN_FEATURE", line_no, key_start, "merge keys ('<<') are forbidden in strict YAML subset",
          )
          return None
        }
        return Some((k, i))
      }
      if first_nospace_colon < 0 {
        first_nospace_colon = i
      }
    } else if cur == ',' || cur == '}' {
      if first_nospace_colon >= 0 {
        self.push_err(
          "E_YAML_SYNTAX", line_no, first_nospace_colon, "expected whitespace after ':' in flow mapping",
        )
      } else {
        self.push_err(
          "E_YAML_SYNTAX", line_no, i, "expected ':' in flow mapping entry",
        )
      }
      return None
    } else if cur == '[' || cur == ']' || cur == '{' {
      self.push_err(
        "E_YAML_SYNTAX", line_no, i, "unexpected flow indicator in mapping key",
      )
      return None
    }
    i += 1
  }
  self.push_err(
    "E_YAML_UNCLOSED_MAPPING", line_no, map_start, "unclosed flow mapping '{'",
  )
  None
}

///|
fn Parser::parse_flow_mapping(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
  depth : Int32,
) -> (YamlNode, Int32)? {
  let next_depth = depth + 1
  if !self.check_depth(next_depth, line_no, start) {
    return None
  }
  let len = chars.length()
  let mut i = skip_ws(chars, start + 1)
  if i >= len || (i > start + 1 && chars[i] == '#') {
    self.push_err(
      "E_YAML_UNCLOSED_MAPPING", line_no, start, "unclosed flow mapping '{'",
    )
    return None
  }
  if chars[i] == '}' {
    return Some(
      ({ value: Mapping([]), span: self.span(line_no, start), }, i + 1),
    )
  }
  let entries : Array[YamlKeyValue] = []
  let seen : Map[String, Bool] = Map([])
  while true {
    if chars[i] == ',' || chars[i] == '}' {
      self.push_err(
        "E_YAML_SYNTAX", line_no, i, "expected entry in flow mapping",
      )
      return None
    }
    let key_start = i
    guard self.parse_flow_key(line_no, chars, start, key_start)
      is Some((key_str, colon_idx)) else {
      return None
    }
    let key_span = self.span(line_no, key_start)
    let val_start = skip_ws(chars, colon_idx + 1)
    if val_start >= len ||
      (val_start > colon_idx + 1 && chars[val_start] == '#') {
      self.push_err(
        "E_YAML_UNCLOSED_MAPPING", line_no, start, "unclosed flow mapping '{'",
      )
      return None
    }
    if chars[val_start] == ',' ||
      chars[val_start] == '}' ||
      chars[val_start] == ']' {
      self.push_err(
        "E_YAML_SYNTAX", line_no, val_start, "expected value in flow mapping",
      )
      return None
    }
    guard self.parse_flow_value(line_no, chars, val_start, next_depth)
      is Some((val_node, next_i)) else {
      return None
    }
    if seen.contains(key_str) {
      self.errors.push({
        code: "E_YAML_DUPLICATE_KEY",
        span: key_span,
        message: "duplicate mapping key '\{key_str}'",
      })
    } else {
      seen[key_str] = true
      entries.push({
        key: key_str,
        key_span,
        value: val_node.value,
        value_span: val_node.span,
      })
    }
    i = skip_ws(chars, next_i)
    if i >= len || (chars[i] == '#' && i > start && is_ws(chars[i - 1])) {
      self.push_err(
        "E_YAML_UNCLOSED_MAPPING", line_no, start, "unclosed flow mapping '{'",
      )
      return None
    }
    if chars[i] == '}' {
      return Some(
        ({ value: Mapping(entries), span: self.span(line_no, start), }, i + 1),
      )
    }
    if chars[i] == ',' {
      let after_comma = i + 1
      i = skip_ws(chars, after_comma)
      if i >= len || (i > after_comma && chars[i] == '#') {
        self.push_err(
          "E_YAML_UNCLOSED_MAPPING", line_no, start, "unclosed flow mapping '{'",
        )
        return None
      }
      continue
    }
    self.push_err(
      "E_YAML_SYNTAX", line_no, i, "expected ',' or '}' in flow mapping",
    )
    return None
  }
  None
}

///|
fn Parser::parse_inline_value(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  start : Int32,
  depth : Int32,
) -> YamlNode? {
  let ch = chars[start]
  if ch == '[' || (self.allow_flow_mappings && ch == '{') {
    let parsed = if ch == '[' {
      self.parse_flow_sequence(line_no, chars, start, depth)
    } else {
      self.parse_flow_mapping(line_no, chars, start, depth)
    }
    guard parsed is Some((node, next_i)) else { return None }
    if self.check_trailing(line_no, chars, next_i) {
      Some(node)
    } else {
      None
    }
  } else if ch == '"' || ch == '\'' {
    guard self.parse_quoted(line_no, chars, start) is Some((s, next_i)) else {
      return None
    }
    if self.check_trailing(line_no, chars, next_i) {
      Some({ value: Scalar(s), span: self.span(line_no, start), })
    } else {
      None
    }
  } else {
    guard self.parse_plain_scalar(line_no, chars, start, false) is Some((s, _)) else {
      return None
    }
    Some({ value: Scalar(s), span: self.span(line_no, start), })
  }
}

///|
fn Parser::parse_mapping_entry(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  key_start : Int32,
  key_indent : Int32,
  depth : Int32,
) -> YamlKeyValue? {
  let len = chars.length()
  let ch = chars[key_start]
  if forbidden_indicator_msg(ch) is Some(msg) {
    self.push_err("E_YAML_FORBIDDEN_FEATURE", line_no, key_start, msg)
    return None
  }
  let (key_str, colon_idx) = if ch == '"' || ch == '\'' {
    guard self.parse_quoted(line_no, chars, key_start) is Some((k, after_key)) else {
      return None
    }
    let c = skip_ws(chars, after_key)
    if c >= len || chars[c] != ':' || (c + 1 < len && !is_ws(chars[c + 1])) {
      self.push_err(
        "E_YAML_SYNTAX", line_no, c, "expected ':' after quoted mapping key",
      )
      return None
    }
    (k, c)
  } else {
    guard find_unquoted_colon(chars, key_start) is Some(c) else {
      if ch == '?' && (key_start + 1 >= len || is_ws(chars[key_start + 1])) {
        self.push_err(
          "E_YAML_FORBIDDEN_FEATURE", line_no, key_start, "explicit complex keys ('?') are forbidden in strict YAML subset",
        )
      } else {
        self.push_err(
          "E_YAML_SYNTAX", line_no, key_start, "expected ':' in mapping entry",
        )
      }
      return None
    }
    let mut key_end = c
    while key_end > key_start && is_ws(chars[key_end - 1]) {
      key_end -= 1
    }
    if key_end == key_start {
      self.push_err("E_YAML_SYNTAX", line_no, key_start, "empty mapping key")
      return None
    }
    if chars[key_end - 1] == ':' {
      self.push_err(
        "E_YAML_UNQUOTED_COLON",
        line_no,
        key_end - 1,
        "unquoted mapping key ending with ':' must be quoted",
      )
      return None
    }
    let k = slice_chars(chars, key_start, key_end)
    if k == "<<" {
      self.push_err(
        "E_YAML_FORBIDDEN_FEATURE", line_no, key_start, "merge keys ('<<') are forbidden in strict YAML subset",
      )
      return None
    }
    (k, c)
  }
  let key_span = self.span(line_no, key_start)
  let val_start = skip_ws(chars, colon_idx + 1)
  let val_node : YamlNode = if val_start < len && chars[val_start] != '#' {
    guard self.parse_inline_value(line_no, chars, val_start, depth)
      is Some(node) else {
      return None
    }
    node
  } else {
    match self.peek_active() {
      Some((next_idx, next_indent)) if next_indent > key_indent => {
        ignore(next_idx)
        guard self.parse_block_node(next_indent, depth) is Some(child) else {
          return None
        }
        child
      }
      Some((next_idx, next_indent)) if next_indent == key_indent &&
        is_seq_indicator(self.lines[next_idx].chars, next_indent) => {
        guard self.parse_block_sequence(next_indent, depth) is Some(child) else {
          return None
        }
        child
      }
      _ => { value: Scalar(""), span: self.span(line_no, colon_idx + 1), }
    }
  }
  Some({
    key: key_str,
    key_span,
    value: val_node.value,
    value_span: val_node.span,
  })
}

///|
fn Parser::parse_mapping_tail(
  self : Parser,
  expected_indent : Int32,
  map_depth : Int32,
  entries : Array[YamlKeyValue],
  seen : Map[String, Bool],
  initial_span : YamlSpan,
) -> YamlNode? {
  let mut map_span = initial_span
  while self.peek_active() is Some((line_idx, indent)) {
    if indent < expected_indent {
      break
    }
    let line = self.lines[line_idx]
    if indent > expected_indent {
      self.push_err(
        "E_YAML_BAD_INDENT",
        line.line_no,
        indent,
        "unexpected indentation in mapping",
      )
      self.pos = line_idx + 1
      return None
    }
    if is_seq_indicator(line.chars, indent) {
      self.push_err(
        "E_YAML_SYNTAX",
        line.line_no,
        indent,
        "unexpected sequence item in mapping",
      )
      self.pos = line_idx + 1
      return None
    }
    self.pos = line_idx + 1
    if entries.length() == 0 {
      map_span = self.span(line.line_no, indent)
    }
    guard self.parse_mapping_entry(
        line.line_no,
        line.chars,
        indent,
        indent,
        map_depth,
      )
      is Some(kv) else {
      return None
    }
    if seen.contains(kv.key) {
      self.errors.push({
        code: "E_YAML_DUPLICATE_KEY",
        span: kv.key_span,
        message: "duplicate mapping key '\{kv.key}'",
      })
    } else {
      seen[kv.key] = true
      entries.push(kv)
    }
  }
  Some({ value: Mapping(entries), span: map_span, })
}

///|
fn Parser::parse_seq_item(
  self : Parser,
  line_no : Int32,
  chars : Array[Char],
  dash_idx : Int32,
  seq_depth : Int32,
) -> YamlNode? {
  let len = chars.length()
  let mut i = dash_idx + 1
  while i < len {
    if chars[i] == ' ' {
      i += 1
    } else if chars[i] == '\t' {
      self.push_err(
        "E_YAML_TAB_INDENT", line_no, i, "tabs are forbidden for indentation",
      )
      return None
    } else {
      break
    }
  }
  if i >= len || chars[i] == '#' {
    match self.peek_active() {
      Some((_, next_indent)) if next_indent > dash_idx =>
        self.parse_block_node(next_indent, seq_depth)
      _ => Some({ value: Scalar(""), span: self.span(line_no, dash_idx), })
    }
  } else if is_seq_indicator(chars, i) {
    let inner_depth = seq_depth + 1
    if !self.check_depth(inner_depth, line_no, i) {
      return None
    }
    guard self.parse_seq_item(line_no, chars, i, inner_depth) is Some(first) else {
      return None
    }
    self.parse_block_sequence_tail(
      i,
      inner_depth,
      [first],
      self.span(line_no, i),
    )
  } else if is_mapping_start(chars, i) {
    let map_depth = seq_depth + 1
    if !self.check_depth(map_depth, line_no, i) {
      return None
    }
    guard self.parse_mapping_entry(line_no, chars, i, i, map_depth)
      is Some(first_kv) else {
      return None
    }
    let seen : Map[String, Bool] = Map([(first_kv.key, true)])
    self.parse_mapping_tail(i, map_depth, [first_kv], seen, first_kv.key_span)
  } else {
    self.parse_inline_value(line_no, chars, i, seq_depth)
  }
}

///|
fn Parser::parse_block_sequence_tail(
  self : Parser,
  seq_indent : Int32,
  seq_depth : Int32,
  items : Array[YamlNode],
  seq_span : YamlSpan,
) -> YamlNode? {
  while self.peek_active() is Some((line_idx, indent)) {
    if indent < seq_indent {
      break
    }
    let line = self.lines[line_idx]
    if indent > seq_indent {
      self.push_err(
        "E_YAML_BAD_INDENT",
        line.line_no,
        indent,
        "unexpected indentation in sequence",
      )
      self.pos = line_idx + 1
      return None
    }
    if !is_seq_indicator(line.chars, indent) {
      break
    }
    self.pos = line_idx + 1
    guard self.parse_seq_item(line.line_no, line.chars, indent, seq_depth)
      is Some(item) else {
      return None
    }
    items.push(item)
  }
  Some({ value: Sequence(items), span: seq_span, })
}

///|
fn Parser::parse_block_sequence(
  self : Parser,
  seq_indent : Int32,
  depth : Int32,
) -> YamlNode? {
  if self.pos >= self.lines.length() {
    return None
  }
  let start_line_no = self.lines[self.pos].line_no
  let seq_depth = depth + 1
  if !self.check_depth(seq_depth, start_line_no, seq_indent) {
    return None
  }
  self.parse_block_sequence_tail(
    seq_indent,
    seq_depth,
    [],
    self.span(start_line_no, seq_indent),
  )
}

///|
fn Parser::parse_block_node(
  self : Parser,
  expected_indent : Int32,
  depth : Int32,
) -> YamlNode? {
  let line_idx = self.pos
  if line_idx >= self.lines.length() {
    return None
  }
  let line = self.lines[line_idx]
  if is_seq_indicator(line.chars, expected_indent) {
    self.parse_block_sequence(expected_indent, depth)
  } else if is_mapping_start(line.chars, expected_indent) {
    let map_depth = depth + 1
    if !self.check_depth(map_depth, line.line_no, expected_indent) {
      return None
    }
    self.parse_mapping_tail(
      expected_indent,
      map_depth,
      [],
      Map([]),
      self.span(line.line_no, expected_indent),
    )
  } else if expected_indent + 1 < line.chars.length() &&
    line.chars[expected_indent] == '?' &&
    is_ws(line.chars[expected_indent + 1]) {
    self.push_err(
      "E_YAML_FORBIDDEN_FEATURE",
      line.line_no,
      expected_indent,
      "explicit complex keys ('?') are forbidden in strict YAML subset",
    )
    None
  } else {
    self.pos = line_idx + 1
    self.parse_inline_value(line.line_no, line.chars, expected_indent, depth)
  }
}

///|
/// Parse a strict YAML subset document into a positioned AST (`YamlNode`),
/// returning 1-based line/col `YamlError` diagnostics on any violation.
pub fn parse_yaml(
  input : String,
  base_line? : Int32,
  base_col? : Int32,
  allow_flow_mappings? : Bool,
) -> Result[YamlNode, Array[YamlError]] {
  let base_line = base_line.unwrap_or(1)
  let base_col = base_col.unwrap_or(1)
  let parser : Parser = {
    lines: split_lines(input, base_line),
    pos: 0,
    base_col,
    errors: [],
    allow_flow_mappings: allow_flow_mappings.unwrap_or(false),
  }
  guard parser.peek_active() is Some((_, top_indent)) else {
    if parser.errors.length() > 0 {
      return Err(parser.errors)
    }
    return Ok({ value: Mapping([]), span: { line: base_line, col: base_col, }, })
  }
  let node_opt = parser.parse_block_node(top_indent, 0)
  if parser.errors.length() == 0 {
    if parser.peek_active() is Some((rem_idx, rem_indent)) {
      let rem_line = parser.lines[rem_idx]
      let code = if rem_indent != top_indent {
        "E_YAML_BAD_INDENT"
      } else {
        "E_YAML_SYNTAX"
      }
      parser.push_err(
        code,
        rem_line.line_no,
        rem_indent,
        "unexpected trailing content at top level",
      )
    }
  }
  if parser.errors.length() > 0 {
    Err(parser.errors)
  } else {
    match node_opt {
      Some(node) => Ok(node)
      None =>
        Err([
          {
            code: "E_YAML_SYNTAX",
            span: { line: base_line, col: base_col, },
            message: "failed to parse YAML document",
          },
        ])
    }
  }
}
