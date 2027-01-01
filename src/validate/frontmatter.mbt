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
fn is_n_ascii_digits(s : String, width : Int32) -> Bool {
  let mut count = 0
  for ch in s {
    if !is_ascii_digit(ch) {
      return false
    }
    count += 1
  }
  count == width
}

///|
fn effective_id_width(id_width : Int32) -> Int32 {
  if id_width < 1 || id_width > 12 {
    6
  } else {
    id_width
  }
}

///|
const MAX_DIAG_SUMMARY_ITEMS : Int32 = 16

///|
const MAX_DIAG_SUMMARY_CODE_UNITS : Int32 = 256

///|
fn char_utf16_len(ch : Char) -> Int32 {
  if ch.to_int() > 0xffff {
    2
  } else {
    1
  }
}

///|
fn truncate_utf16_prefix(s : String, max_code_units : Int32) -> String {
  if max_code_units <= 0 {
    return ""
  }
  let buf = StringBuilder()
  let mut used : Int32 = 0
  for ch in s {
    let w = char_utf16_len(ch)
    if used + w > max_code_units {
      break
    }
    buf.write_char(ch)
    used += w
  }
  buf.to_string()
}

///|
fn format_bounded_summary(
  items : Array[String],
  sep : String,
  trunc_suffix : String,
) -> String {
  let sep_len = sep.length()
  let count = items.length()
  if count <= MAX_DIAG_SUMMARY_ITEMS {
    let mut total : Int32 = 0
    let mut fits = true
    for i, item in items {
      let step = (if i > 0 { sep_len } else { 0 }) + item.length()
      if total + step > MAX_DIAG_SUMMARY_CODE_UNITS {
        fits = false
        break
      }
      total += step
    }
    if fits {
      let buf = StringBuilder()
      for i, item in items {
        if i > 0 {
          buf.write_string(sep)
        }
        buf.write_string(item)
      }
      return buf.to_string()
    }
  }
  let budget = MAX_DIAG_SUMMARY_CODE_UNITS - trunc_suffix.length()
  let limit = if count < MAX_DIAG_SUMMARY_ITEMS {
    count
  } else {
    MAX_DIAG_SUMMARY_ITEMS
  }
  let buf = StringBuilder()
  let mut used : Int32 = 0
  for i = 0; i < limit; i = i + 1 {
    let item = items[i]
    let step = (if i > 0 { sep_len } else { 0 }) + item.length()
    if used + step > budget {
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
      buf.write_string(sep)
    }
    buf.write_string(item)
    used += step
  }
  buf.write_string(trunc_suffix)
  buf.to_string()
}

///|
fn format_allowed_statuses(allowed : Array[String]) -> String {
  format_bounded_summary(allowed, ", ", ", ...")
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
  id_width : Int32,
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
          "Frontmatter '\{key_name}' must be a non-empty list of \{id_width}-digit ADR IDs",
        )
        return result
      }
      for item in items {
        match item.value {
          @yaml.YamlValue::Scalar(s) =>
            if is_n_ascii_digits(s, id_width) {
              result.push(s)
            } else {
              push_plane1(
                diags,
                "E_FM_INVALID_EDGE",
                item.span.line,
                item.span.col,
                "Invalid ADR ID '\{s}' in '\{key_name}': expected \{id_width} ASCII digits",
              )
            }
          _ =>
            push_plane1(
              diags,
              "E_FM_INVALID_EDGE",
              item.span.line,
              item.span.col,
              "Each entry in '\{key_name}' must be a \{id_width}-digit ADR ID string",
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
        "Frontmatter '\{key_name}' must be a non-empty list of \{id_width}-digit ADR IDs",
      )
  }
  result
}

///|
fn invalid_field_diag_code(field_name : String) -> String {
  match field_name {
    "affected_components" => "E_FM_INVALID_COMPONENTS"
    "tags" => "E_FM_INVALID_TAGS"
    _ => "E_FM_INVALID_FIELD"
  }
}

///|
fn missing_field_diag_code(field_name : String) -> String {
  match field_name {
    "affected_components" => "E_FM_MISSING_COMPONENTS"
    _ => "E_FM_MISSING_FIELD"
  }
}

///|
fn split_fm_lines(fm_text : String) -> Array[String] {
  let lines : Array[String] = []
  let buf = StringBuilder()
  for ch in fm_text {
    if ch == '\n' {
      lines.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(ch)
    }
  }
  lines.push(buf.to_string())
  lines
}

///|
fn is_blank_or_comment_line(line : String) -> Bool {
  for ch in line {
    if ch == ' ' || ch == '\t' {
      continue
    }
    return ch == '#'
  }
  true
}

///|
fn slice_inline_raw(line : String, start_col : Int32) -> String {
  let chars = string_to_chars(line)
  let len = chars.length()
  let start = if start_col > 1 { start_col - 1 } else { 0 }
  if start >= len {
    return ""
  }
  let mut end = len
  while end > start && is_yaml_ws(chars[end - 1]) {
    end -= 1
  }
  let buf = StringBuilder()
  for i = start; i < end; i = i + 1 {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
fn slice_raw_value(
  kv : @yaml.YamlKeyValue,
  next_key_line : Int32?,
  fm_lines : Array[String],
) -> String {
  let line_count = fm_lines.length()
  // Frontmatter YAML spans start at base_line=2 (after the opening '---').
  if kv.value_span.line == kv.key_span.line {
    let idx = kv.value_span.line - 2
    if idx < 0 || idx >= line_count {
      return ""
    }
    return slice_inline_raw(fm_lines[idx], kv.value_span.col)
  }
  let mut start = kv.value_span.line - 2
  if start < 0 {
    start = 0
  }
  let mut end = match next_key_line {
    Some(line_no) => line_no - 2
    None => line_count
  }
  if end > line_count {
    end = line_count
  }
  while start < end && is_blank_or_comment_line(fm_lines[start]) {
    start += 1
  }
  while end > start && is_blank_or_comment_line(fm_lines[end - 1]) {
    end -= 1
  }
  join_lines(fm_lines, start, end)
}

///|
fn extract_trimmed_scalar_list(val : @yaml.YamlValue) -> Array[String]? {
  match val {
    @yaml.YamlValue::Sequence(items) => {
      let out : Array[String] = []
      for item in items {
        match item.value {
          @yaml.YamlValue::Scalar(s) => {
            let trimmed = trim_ws(s)
            if !trimmed.is_empty() {
              out.push(trimmed)
            }
          }
          _ => return None
        }
      }
      Some(out)
    }
    _ => None
  }
}

///|
fn extract_raw_scalar_list(items : Array[@yaml.YamlNode]) -> Array[String]? {
  let out : Array[String] = []
  for item in items {
    match item.value {
      @yaml.YamlValue::Scalar(s) => out.push(s)
      _ => return None
    }
  }
  Some(out)
}

///|
fn to_extra_value(
  kv : @yaml.YamlKeyValue,
  next_key_line : Int32?,
  fm_lines : Array[String],
) -> @ir.ExtraValue {
  match kv.value {
    @yaml.YamlValue::Scalar(s) => @ir.ExtraValue::Scalar(s)
    @yaml.YamlValue::Sequence(items) =>
      match extract_raw_scalar_list(items) {
        Some(strs) => @ir.ExtraValue::Items(strs)
        None =>
          @ir.ExtraValue::Raw(slice_raw_value(kv, next_key_line, fm_lines))
      }
    @yaml.YamlValue::Mapping(_) =>
      @ir.ExtraValue::Raw(slice_raw_value(kv, next_key_line, fm_lines))
  }
}

///|
priv enum UntypedRoute {
  Components(Array[String])
  Tags(Array[String])
  Extra(@ir.ExtraField)
}

///|
fn route_untyped_field(
  kv : @yaml.YamlKeyValue,
  next_key_line : Int32?,
  fm_lines : Array[String],
) -> UntypedRoute {
  if kv.key == "affected_components" {
    match extract_trimmed_scalar_list(kv.value) {
      Some(vals) => return Components(vals)
      None => ()
    }
  } else if kv.key == "tags" {
    match extract_trimmed_scalar_list(kv.value) {
      Some(vals) => return Tags(vals)
      None => ()
    }
  }
  Extra({ key: kv.key, value: to_extra_value(kv, next_key_line, fm_lines), })
}

///|
fn validate_declared_field(
  spec : @ir.FieldSpec,
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  from_config : Bool,
  diags : Array[@ir.Diagnostic],
) -> Array[String] {
  let code = invalid_field_diag_code(spec.name)
  let values : Array[String] = []
  if spec.is_list {
    match val {
      @yaml.YamlValue::Sequence(items) => {
        if items.length() < spec.min_items {
          push_plane1(
            diags,
            code,
            val_span.line,
            val_span.col,
            "Frontmatter '\{spec.name}' must contain at least \{spec.min_items} non-empty entries",
          )
        }
        for item in items {
          match item.value {
            @yaml.YamlValue::Scalar(s) => {
              let trimmed = trim_ws(s)
              if trimmed.is_empty() {
                push_plane1(
                  diags,
                  code,
                  item.span.line,
                  item.span.col,
                  "Frontmatter '\{spec.name}' entries must be non-empty strings",
                )
              } else {
                values.push(trimmed)
              }
            }
            _ =>
              push_plane1(
                diags,
                code,
                item.span.line,
                item.span.col,
                "Frontmatter '\{spec.name}' entries must be scalar strings",
              )
          }
        }
      }
      @yaml.YamlValue::Scalar(s) if from_config => {
        let trimmed = trim_ws(s)
        if trimmed.is_empty() {
          if spec.required {
            push_plane1(
              diags,
              code,
              val_span.line,
              val_span.col,
              "Frontmatter '\{spec.name}' must be a list of strings",
            )
          } else if spec.min_items > 0 {
            push_plane1(
              diags,
              code,
              val_span.line,
              val_span.col,
              "Frontmatter '\{spec.name}' must contain at least \{spec.min_items} non-empty entries",
            )
          }
        } else {
          if 1 < spec.min_items {
            push_plane1(
              diags,
              code,
              val_span.line,
              val_span.col,
              "Frontmatter '\{spec.name}' must contain at least \{spec.min_items} non-empty entries",
            )
          }
          values.push(trimmed)
        }
      }
      _ =>
        push_plane1(
          diags,
          code,
          val_span.line,
          val_span.col,
          "Frontmatter '\{spec.name}' must be a list of strings",
        )
    }
  } else {
    match val {
      @yaml.YamlValue::Scalar(s) => {
        let trimmed = trim_ws(s)
        if spec.required && trimmed.is_empty() {
          push_plane1(
            diags,
            code,
            val_span.line,
            val_span.col,
            "Frontmatter '\{spec.name}' must be a non-empty string",
          )
        } else if !trimmed.is_empty() {
          values.push(trimmed)
        }
      }
      _ =>
        push_plane1(
          diags,
          code,
          val_span.line,
          val_span.col,
          "Frontmatter '\{spec.name}' must be a scalar string",
        )
    }
  }
  values
}

///|
fn validate_frontmatter(
  fm_text : String,
  schema : @ir.CorpusSchema,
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
  let id_width = effective_id_width(schema.id_width)
  let edge_key_set : Map[String, Bool] = Map([])
  for edge_key in schema.edge_keys {
    edge_key_set[edge_key] = true
  }
  let field_spec_map : Map[String, @ir.FieldSpec] = Map([])
  for spec in schema.field_specs {
    if !field_spec_map.contains(spec.name) {
      field_spec_map[spec.name] = spec
    }
  }
  let mut title_opt : String? = None
  let mut has_title = false
  let mut date_opt : String? = None
  let mut has_date = false
  let mut status_opt : @ir.AdrStatus? = None
  let mut has_status = false
  let seen_fields : Map[String, Bool] = Map([])
  let fm_lines = if schema.from_config { split_fm_lines(fm_text) } else { [] }
  let mut affected_components : Array[String] = []
  let mut tags : Array[String] = []
  let mut depends_on : Array[String] = []
  let mut supersedes : Array[String] = []
  let extra_fields : Array[@ir.ExtraField] = []

  for idx, kv in kvs {
    let next_key_line : Int32? = if idx + 1 < kvs.length() {
      Some(kvs[idx + 1].key_span.line)
    } else {
      None
    }
    match kv.key {
      "title" => {
        has_title = true
        seen_fields["title"] = true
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
        seen_fields["date"] = true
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
            match @ir.AdrStatus::parse_with_allowed(s, schema.status_values) {
              Some(st) => status_opt = Some(st)
              None => {
                let allowed_desc = format_allowed_statuses(schema.status_values)
                push_plane1(
                  diags,
                  "E_FM_INVALID_STATUS",
                  kv.value_span.line,
                  kv.value_span.col,
                  "Invalid frontmatter 'status' value '\{s}': expected one of \{allowed_desc}",
                )
              }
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
      key =>
        if edge_key_set.contains(key) {
          let edges = validate_edge_list(
            key,
            kv.value,
            kv.value_span,
            id_width,
            diags,
          )
          if key == "depends-on" {
            depends_on = edges
          } else if key == "supersedes" {
            supersedes = edges
          } else if schema.from_config {
            extra_fields.push({ key, value: @ir.ExtraValue::Items(edges), })
          }
        } else {
          let is_untyped = match field_spec_map.get(key) {
            Some(spec) => {
              seen_fields[key] = true
              let vals = if !schema.from_config || spec.is_list || spec.required {
                validate_declared_field(
                  spec,
                  kv.value,
                  kv.value_span,
                  schema.from_config,
                  diags,
                )
              } else {
                []
              }
              let is_typed = !schema.from_config || spec.is_list
              if is_typed {
                match key {
                  "affected_components" => affected_components = vals
                  "tags" => tags = vals
                  _ =>
                    if schema.from_config {
                      extra_fields.push({
                        key,
                        value: @ir.ExtraValue::Items(vals),
                      })
                    }
                }
              }
              !is_typed
            }
            None => {
              if !schema.from_config {
                push_plane1(
                  diags,
                  "E_FM_UNKNOWN_KEY",
                  kv.key_span.line,
                  kv.key_span.col,
                  "Unknown frontmatter key '\{key}'",
                )
              }
              schema.from_config
            }
          }
          if is_untyped {
            match route_untyped_field(kv, next_key_line, fm_lines) {
              Components(vals) => affected_components = vals
              Tags(vals) => tags = vals
              Extra(field) => extra_fields.push(field)
            }
          }
        }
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
  let checked_specs : Map[String, Bool] = Map([])
  for spec in schema.field_specs {
    if checked_specs.contains(spec.name) {
      continue
    }
    checked_specs[spec.name] = true
    if spec.name == "title" || spec.name == "date" || spec.name == "status" {
      continue
    }
    if spec.required && !seen_fields.contains(spec.name) {
      push_plane1(
        diags,
        missing_field_diag_code(spec.name),
        root.span.line,
        root.span.col,
        "Missing required frontmatter key '\{spec.name}'",
      )
    }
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
        extra_fields,
      })
    _ => None
  }
}
