///|
fn is_ws(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r'
}

///|
fn trim_ws(s : String) -> String {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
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
    return s
  }
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    buf.write_char(chars[i])
    i += 1
  }
  buf.to_string()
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
fn is_ascii_digit(ch : Char) -> Bool {
  ch >= '0' && ch <= '9'
}

///|
fn digit_value(ch : Char) -> Int32 {
  ch.to_int() - '0'.to_int()
}

///|
fn is_six_ascii_digits(s : String) -> Bool {
  let mut count = 0
  for ch in s {
    if !is_ascii_digit(ch) {
      return false
    }
    count += 1
  }
  count == 6
}

///|
fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Validates an exact `YYYY-MM-DD` Gregorian calendar date string.
fn is_valid_gregorian_date(s : String) -> Bool {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  if chars.length() != 10 {
    return false
  }
  if chars[4] != '-' || chars[7] != '-' {
    return false
  }
  let digit_indices = [0, 1, 2, 3, 5, 6, 8, 9]
  for idx in digit_indices {
    if !is_ascii_digit(chars[idx]) {
      return false
    }
  }
  let year = digit_value(chars[0]) * 1000 +
    digit_value(chars[1]) * 100 +
    digit_value(chars[2]) * 10 +
    digit_value(chars[3])
  let month = digit_value(chars[5]) * 10 + digit_value(chars[6])
  let day = digit_value(chars[8]) * 10 + digit_value(chars[9])
  if year < 1 || month < 1 || month > 12 {
    return false
  }
  let max_day = days_in_month(year, month)
  day >= 1 && day <= max_day
}

///|
fn push_plane1(
  diags : Array[@ir.Diagnostic],
  code : String,
  line : Int32,
  col : Int32,
  message : String,
) -> Unit {
  diags.push(@ir.Diagnostic::new(code, @ir.Plane::Plane1, line, col, message))
}

///|
fn push_yaml_errors(
  diags : Array[@ir.Diagnostic],
  errs : Array[@yaml.YamlError],
) -> Unit {
  for err in errs {
    push_plane1(diags, err.code, err.span.line, err.span.col, err.message)
  }
}

///|
/// Strips an optional leading UTF-8 BOM (`\u{feff}`) and splits the document
/// into normalized lines (handling `\r\n`, `\r`, and `\n`) while preserving
/// exact 1-based line numbers.
fn split_document_lines(source : String) -> Array[String] {
  let raw : Array[Char] = []
  let mut is_first = true
  for ch in source {
    if is_first {
      is_first = false
      if ch == '\u{feff}' {
        continue
      }
    }
    raw.push(ch)
  }
  let lines : Array[String] = []
  let len = raw.length()
  if len == 0 {
    return lines
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < len {
    let ch = raw[i]
    if ch == '\r' {
      lines.push(buf.to_string())
      buf.reset()
      if i + 1 < len && raw[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
    } else if ch == '\n' {
      lines.push(buf.to_string())
      buf.reset()
      i += 1
    } else {
      buf.write_char(ch)
      i += 1
    }
  }
  if !buf.is_empty() {
    lines.push(buf.to_string())
  }
  lines
}

///|
fn is_fm_delimiter_line(line : String) -> Bool {
  let chars : Array[Char] = []
  for ch in line {
    chars.push(ch)
  }
  let len = chars.length()
  if len < 3 || chars[0] != '-' || chars[1] != '-' || chars[2] != '-' {
    return false
  }
  let mut i = 3
  while i < len {
    if chars[i] != ' ' && chars[i] != '\t' {
      return false
    }
    i += 1
  }
  true
}

///|
fn is_blank_line_str(line : String) -> Bool {
  for ch in line {
    if ch != ' ' && ch != '\t' {
      return false
    }
  }
  true
}

///|
fn join_lines(lines : Array[String], start : Int32, end : Int32) -> String {
  let buf = StringBuilder()
  let mut i = start
  while i < end {
    if i > start {
      buf.write_char('\n')
    }
    buf.write_string(lines[i])
    i += 1
  }
  buf.to_string()
}

///|
priv enum FrontmatterExtract {
  Found(fm_text~ : String, body~ : String, body_start_line~ : Int32)
  Empty(body~ : String, body_start_line~ : Int32)
  Missing(body~ : String, body_start_line~ : Int32)
  Unclosed
}

///|
fn extract_frontmatter(
  lines : Array[String],
  diags : Array[@ir.Diagnostic],
) -> FrontmatterExtract {
  let total = lines.length()
  if total == 0 || !is_fm_delimiter_line(lines[0]) {
    push_plane1(
      diags, "E_FM_MISSING", 1, 1, "Document must begin with a YAML frontmatter delimiter '---' on line 1",
    )
    return Missing(body=join_lines(lines, 0, total), body_start_line=1)
  }
  let mut close_idx : Int32 = -1
  let mut i = 1
  while i < total {
    if is_fm_delimiter_line(lines[i]) {
      close_idx = i
      break
    }
    i += 1
  }
  if close_idx < 0 {
    push_plane1(
      diags, "E_FM_UNCLOSED", 1, 1, "Frontmatter starting on line 1 is missing its closing '---' delimiter",
    )
    return Unclosed
  }
  let body = join_lines(lines, close_idx + 1, total)
  let body_start_line = close_idx + 2
  let mut all_blank = true
  let mut j = 1
  while j < close_idx {
    if !is_blank_line_str(lines[j]) {
      all_blank = false
      break
    }
    j += 1
  }
  if close_idx == 1 || all_blank {
    push_plane1(diags, "E_FM_EMPTY", 2, 1, "YAML frontmatter must not be empty")
    return Empty(body~, body_start_line~)
  }
  Found(fm_text=join_lines(lines, 1, close_idx), body~, body_start_line~)
}

///|
fn validate_edge_list(
  key_name : String,
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  diags : Array[@ir.Diagnostic],
) -> Array[String] {
  let result : Array[String] = []
  match val {
    @yaml.YamlValue::Sequence(items) => {
      if items.is_empty() {
        push_plane1(
          diags,
          "E_FM_INVALID_EDGE",
          val_span.line,
          val_span.col,
          "Frontmatter '\{key_name}' must be a non-empty list of 6-digit ADR IDs",
        )
        return result
      }
      for item in items {
        match item.value {
          @yaml.YamlValue::Scalar(s) =>
            if is_six_ascii_digits(s) {
              result.push(s)
            } else {
              push_plane1(
                diags,
                "E_FM_INVALID_EDGE",
                item.span.line,
                item.span.col,
                "Invalid ADR ID '\{s}' in '\{key_name}': expected 6 ASCII digits",
              )
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_EDGE",
              item.span.line,
              item.span.col,
              "Each entry in '\{key_name}' must be a 6-digit ADR ID string",
            )
        }
      }
    }
    _ =>
      push_plane1(
        diags,
        "E_FM_INVALID_EDGE",
        val_span.line,
        val_span.col,
        "Frontmatter '\{key_name}' must be a non-empty list of 6-digit ADR IDs",
      )
  }
  result
}

///|
fn validate_frontmatter(
  fm_text : String,
  diags : Array[@ir.Diagnostic],
) -> @ir.Frontmatter? {
  let root = match @yaml.parse_yaml(fm_text, base_line=2, base_col=1) {
    Err(errs) => {
      push_yaml_errors(diags, errs)
      return None
    }
    Ok(node) => node
  }
  let kvs = match root.value {
    @yaml.YamlValue::Mapping(entries) => entries
    _ => {
      push_plane1(
        diags,
        "E_FM_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "YAML frontmatter must be a top-level mapping",
      )
      return None
    }
  }
  if kvs.is_empty() {
    push_plane1(
      diags,
      "E_FM_EMPTY",
      root.span.line,
      root.span.col,
      "YAML frontmatter must not be empty",
    )
    return None
  }

  let before_errs = diags.length()
  let mut title_opt : String? = None
  let mut has_title = false
  let mut date_opt : String? = None
  let mut has_date = false
  let mut status_opt : @ir.AdrStatus? = None
  let mut has_status = false
  let mut has_components = false
  let affected_components : Array[String] = []
  let tags : Array[String] = []
  let mut depends_on : Array[String] = []
  let mut supersedes : Array[String] = []

  for kv in kvs {
    match kv.key {
      "title" => {
        has_title = true
        match kv.value {
          @yaml.YamlValue::Scalar(s) => {
            let trimmed = trim_ws(s)
            if trimmed.is_empty() {
              push_plane1(
                diags,
                "E_FM_INVALID_TITLE",
                kv.value_span.line,
                kv.value_span.col,
                "Frontmatter 'title' must be a non-empty string",
              )
            } else {
              title_opt = Some(trimmed)
            }
          }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_TITLE",
              kv.value_span.line,
              kv.value_span.col,
              "Frontmatter 'title' must be a scalar string",
            )
        }
      }
      "date" => {
        has_date = true
        match kv.value {
          @yaml.YamlValue::Scalar(s) =>
            if is_valid_gregorian_date(s) {
              date_opt = Some(s)
            } else {
              push_plane1(
                diags,
                "E_FM_INVALID_DATE",
                kv.value_span.line,
                kv.value_span.col,
                "Frontmatter 'date' must be a valid Gregorian calendar date in YYYY-MM-DD format (got '\{s}')",
              )
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_DATE",
              kv.value_span.line,
              kv.value_span.col,
              "Frontmatter 'date' must be a YYYY-MM-DD scalar string",
            )
        }
      }
      "status" => {
        has_status = true
        match kv.value {
          @yaml.YamlValue::Scalar(s) =>
            match @ir.AdrStatus::parse(s) {
              Some(st) => status_opt = Some(st)
              None =>
                push_plane1(
                  diags,
                  "E_FM_INVALID_STATUS",
                  kv.value_span.line,
                  kv.value_span.col,
                  "Invalid frontmatter 'status' value '\{s}': expected proposed, accepted, superseded, or withdrawn",
                )
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_STATUS",
              kv.value_span.line,
              kv.value_span.col,
              "Frontmatter 'status' must be a scalar string",
            )
        }
      }
      "affected_components" => {
        has_components = true
        match kv.value {
          @yaml.YamlValue::Sequence(items) =>
            if items.is_empty() {
              push_plane1(
                diags,
                "E_FM_INVALID_COMPONENTS",
                kv.value_span.line,
                kv.value_span.col,
                "Frontmatter 'affected_components' must contain at least one non-empty component name",
              )
            } else {
              for item in items {
                match item.value {
                  @yaml.YamlValue::Scalar(s) => {
                    let trimmed = trim_ws(s)
                    if trimmed.is_empty() {
                      push_plane1(
                        diags,
                        "E_FM_INVALID_COMPONENTS",
                        item.span.line,
                        item.span.col,
                        "Frontmatter 'affected_components' entries must be non-empty strings",
                      )
                    } else {
                      affected_components.push(trimmed)
                    }
                  }
                  _ =>
                    push_plane1(
                      diags,
                      "E_FM_INVALID_COMPONENTS",
                      item.span.line,
                      item.span.col,
                      "Frontmatter 'affected_components' entries must be scalar strings",
                    )
                }
              }
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_COMPONENTS",
              kv.value_span.line,
              kv.value_span.col,
              "Frontmatter 'affected_components' must be a list of non-empty strings",
            )
        }
      }
      "tags" =>
        match kv.value {
          @yaml.YamlValue::Sequence(items) =>
            for item in items {
              match item.value {
                @yaml.YamlValue::Scalar(s) => {
                  let trimmed = trim_ws(s)
                  if trimmed.is_empty() {
                    push_plane1(
                      diags,
                      "E_FM_INVALID_TAGS",
                      item.span.line,
                      item.span.col,
                      "Frontmatter 'tags' entries must be non-empty strings",
                    )
                  } else {
                    tags.push(trimmed)
                  }
                }
                _ =>
                  push_plane1(
                    diags,
                    "E_FM_INVALID_TAGS",
                    item.span.line,
                    item.span.col,
                    "Frontmatter 'tags' entries must be scalar strings",
                  )
              }
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_TAGS",
              kv.value_span.line,
              kv.value_span.col,
              "Frontmatter 'tags' must be a list of strings",
            )
        }
      "depends-on" =>
        depends_on = validate_edge_list(
          "depends-on",
          kv.value,
          kv.value_span,
          diags,
        )
      "supersedes" =>
        supersedes = validate_edge_list(
          "supersedes",
          kv.value,
          kv.value_span,
          diags,
        )
      _ =>
        push_plane1(
          diags,
          "E_FM_UNKNOWN_KEY",
          kv.key_span.line,
          kv.key_span.col,
          "Unknown frontmatter key '\{kv.key}'",
        )
    }
  }

  if !has_title {
    push_plane1(
      diags,
      "E_FM_MISSING_TITLE",
      root.span.line,
      root.span.col,
      "Missing required frontmatter key 'title'",
    )
  }
  if !has_date {
    push_plane1(
      diags,
      "E_FM_MISSING_DATE",
      root.span.line,
      root.span.col,
      "Missing required frontmatter key 'date'",
    )
  }
  if !has_status {
    push_plane1(
      diags,
      "E_FM_MISSING_STATUS",
      root.span.line,
      root.span.col,
      "Missing required frontmatter key 'status'",
    )
  }
  if !has_components {
    push_plane1(
      diags,
      "E_FM_MISSING_COMPONENTS",
      root.span.line,
      root.span.col,
      "Missing required frontmatter key 'affected_components'",
    )
  }

  if diags.length() > before_errs {
    return None
  }
  match (title_opt, date_opt, status_opt) {
    (Some(title), Some(date), Some(status)) =>
      Some({
        title,
        date,
        status,
        affected_components,
        tags,
        depends_on,
        supersedes,
      })
    _ => None
  }
}
