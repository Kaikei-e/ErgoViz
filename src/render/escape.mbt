///|
fn write_escaped_text(buf : StringBuilder, s : String) -> Unit {
  for ch in s {
    match ch {
      '&' => buf.write_string("&amp;")
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      '"' => buf.write_string("&quot;")
      '\'' => buf.write_string("&#39;")
      _ => buf.write_char(ch)
    }
  }
}

///|
/// Escapes text for safe insertion into HTML/SVG text nodes.
pub fn escape_html_text(s : String) -> String {
  let buf = StringBuilder(capacity=s.length())
  write_escaped_text(buf, s)
  buf.to_string()
}

///|
fn write_escaped_attr(buf : StringBuilder, s : String) -> Unit {
  for ch in s {
    match ch {
      '&' => buf.write_string("&amp;")
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      '"' => buf.write_string("&quot;")
      '\'' => buf.write_string("&#39;")
      '\n' => buf.write_string("&#10;")
      '\r' => buf.write_string("&#13;")
      '\t' => buf.write_string("&#9;")
      _ => buf.write_char(ch)
    }
  }
}

///|
/// Escapes text for safe insertion inside double-quoted HTML/SVG attributes.
pub fn escape_html_attr(s : String) -> String {
  let buf = StringBuilder(capacity=s.length())
  write_escaped_attr(buf, s)
  buf.to_string()
}

///|
fn is_ascii_ws(cu : Int32) -> Bool {
  cu == 0x20 || cu == 0x09 || cu == 0x0a || cu == 0x0d || cu == 0x0c
}

///|
fn trim_ascii_whitespace(s : String) -> String {
  let len = s.length()
  let mut start = 0
  while start < len && is_ascii_ws(s.code_unit_at(start).to_int()) {
    start += 1
  }
  let mut end = len
  while end > start && is_ascii_ws(s.code_unit_at(end - 1).to_int()) {
    end -= 1
  }
  if start == 0 && end == len {
    return s
  }
  let buf = StringBuilder(capacity=end - start)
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
fn ascii_lower_unit(cu : Int32) -> Int32 {
  if cu >= 0x41 && cu <= 0x5a {
    cu + 32
  } else {
    cu
  }
}

///|
fn has_ascii_prefix_ci(s : String, lower_prefix : String) -> Bool {
  let p_len = lower_prefix.length()
  if s.length() < p_len {
    return false
  }
  let mut i = 0
  while i < p_len {
    if ascii_lower_unit(s.code_unit_at(i).to_int()) !=
      lower_prefix.code_unit_at(i).to_int() {
      return false
    }
    i += 1
  }
  true
}

///|
fn contains_ascii_control(s : String) -> Bool {
  for ch in s {
    let code = ch.to_int()
    if code <= 0x20 || code == 0x7f {
      return true
    }
  }
  false
}

///|
fn contains_pct_crlf(s : String) -> Bool {
  let len = s.length()
  let mut i = 0
  while i + 2 < len {
    if s.code_unit_at(i).to_int() == 0x25 &&
      s.code_unit_at(i + 1).to_int() == 0x30 {
      let third = ascii_lower_unit(s.code_unit_at(i + 2).to_int())
      if third == 0x61 || third == 0x64 {
        return true
      }
    }
    i += 1
  }
  false
}

///|
fn is_fragment_url(trimmed : String) -> Bool {
  !trimmed.is_empty() && trimmed.code_unit_at(0).to_int() == 0x23
}

///|
fn is_valid_http_authority(trimmed : String, host_start : Int32) -> Bool {
  if trimmed.length() <= host_start {
    return false
  }
  let first = trimmed.code_unit_at(host_start).to_int()
  if first <= 0x20 ||
    first == 0x2f ||
    first == 0x5c ||
    first == 0x3f ||
    first == 0x23 {
    return false
  }
  let mut i = host_start
  while i < trimmed.length() {
    let cu = trimmed.code_unit_at(i).to_int()
    if cu == 0x2f || cu == 0x3f || cu == 0x23 {
      break
    }
    if cu <= 0x20 || cu == 0x5c {
      return false
    }
    i += 1
  }
  true
}

///|
/// Validates whether a URL uses an allowed safe scheme (`https:`, `http:`,
/// `mailto:`) or a same-document `#` fragment.
pub fn is_allowed_url(url : String) -> Bool {
  let trimmed = trim_ascii_whitespace(url)
  if trimmed.is_empty() {
    return false
  }
  if contains_ascii_control(trimmed) {
    return false
  }
  if is_fragment_url(trimmed) {
    for ch in trimmed {
      let code = ch.to_int()
      if code <= 0x20 || code == 0x7f {
        return false
      }
    }
    return true
  }
  if has_ascii_prefix_ci(trimmed, "https://") {
    return is_valid_http_authority(trimmed, 8)
  }
  if has_ascii_prefix_ci(trimmed, "http://") {
    return is_valid_http_authority(trimmed, 7)
  }
  if has_ascii_prefix_ci(trimmed, "mailto:") {
    if trimmed.length() <= 7 || contains_pct_crlf(trimmed) {
      return false
    }
    let first_addr = trimmed.code_unit_at(7).to_int()
    return first_addr > 0x20 && first_addr != 0x2f
  }
  false
}
