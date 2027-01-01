///|
fn string_to_chars(s : String) -> Array[Char] {
  let out : Array[Char] = []
  for ch in s {
    out.push(ch)
  }
  out
}

///|
fn is_yaml_ws(ch : Char) -> Bool {
  ch == ' ' || ch == '\t'
}

///|
fn is_doc_marker_chars(chars : Array[Char], idx : Int32) -> Bool {
  let len = chars.length()
  if idx + 3 > len {
    return false
  }
  let c = chars[idx]
  let triple = (c == '-' && chars[idx + 1] == '-' && chars[idx + 2] == '-') ||
    (c == '.' && chars[idx + 1] == '.' && chars[idx + 2] == '.')
  triple && (idx + 3 == len || is_yaml_ws(chars[idx + 3]))
}

///|
fn is_seq_line_at_col0(chars : Array[Char]) -> Bool {
  let len = chars.length()
  if len == 0 || chars[0] != '-' {
    return false
  }
  if is_doc_marker_chars(chars, 0) {
    return false
  }
  len == 1 || is_yaml_ws(chars[1])
}

///|
fn is_comment_or_blank_chars(chars : Array[Char]) -> Bool {
  let len = chars.length()
  let mut i = 0
  while i < len && is_yaml_ws(chars[i]) {
    i += 1
  }
  i >= len || chars[i] == '#'
}

///|
fn matches_literal(chars : Array[Char], start : Int32, lit : String) -> Bool {
  let lit_chars = string_to_chars(lit)
  let lit_len = lit_chars.length()
  if start + lit_len > chars.length() {
    return false
  }
  for k = 0; k < lit_len; k = k + 1 {
    if chars[start + k] != lit_chars[k] {
      return false
    }
  }
  true
}

///|
const MAX_INLINE_RULES_DEPTH : Int32 = 64

///|
priv enum RulesKeyMatch {
  BlockOnly
  InlineValue(Int32)
}

///|
/// Detects a top-level column-0 `rules:` key (plain or quoted).
/// Returns `Some(BlockOnly)` when no inline value follows, or
/// `Some(InlineValue(val_start))` with the 0-based char offset of the inline value.
fn match_top_level_rules_key(chars : Array[Char]) -> RulesKeyMatch? {
  let len = chars.length()
  let key_end = if matches_literal(chars, 0, "rules") {
    5
  } else if matches_literal(chars, 0, "\"rules\"") {
    7
  } else if matches_literal(chars, 0, "'rules'") {
    7
  } else {
    return None
  }
  let mut i = key_end
  while i < len && is_yaml_ws(chars[i]) {
    i += 1
  }
  if i >= len || chars[i] != ':' {
    return None
  }
  if i + 1 < len && !is_yaml_ws(chars[i + 1]) {
    return None
  }
  let mut v = i + 1
  while v < len && is_yaml_ws(chars[v]) {
    v += 1
  }
  if v < len && chars[v] != '#' {
    Some(RulesKeyMatch::InlineValue(v))
  } else {
    Some(RulesKeyMatch::BlockOnly)
  }
}

///|
fn is_token_boundary(chars : Array[Char], idx : Int32) -> Bool {
  if idx <= 0 {
    return true
  }
  let prev = chars[idx - 1]
  prev == ' ' ||
  prev == '\t' ||
  prev == '[' ||
  prev == '{' ||
  prev == ',' ||
  prev == ':'
}

///|
fn strip_inline_comment_end(chars : Array[Char], start : Int32) -> Int32 {
  let len = chars.length()
  let mut i = start
  let mut raw_end = len
  while i < len {
    let ch = chars[i]
    if ch == '"' && is_token_boundary(chars, i) {
      i += 1
      while i < len {
        if chars[i] == '\\' {
          if i + 1 < len {
            i += 2
          } else {
            i += 1
          }
          continue
        }
        if chars[i] == '"' {
          i += 1
          break
        }
        i += 1
      }
      continue
    }
    if ch == '\'' && is_token_boundary(chars, i) {
      i += 1
      while i < len {
        if chars[i] == '\'' {
          if i + 1 < len && chars[i + 1] == '\'' {
            i += 2
            continue
          }
          i += 1
          break
        }
        i += 1
      }
      continue
    }
    if ch == '#' && i > start && is_yaml_ws(chars[i - 1]) {
      raw_end = i
      break
    }
    i += 1
  }
  while raw_end > start && is_yaml_ws(chars[raw_end - 1]) {
    raw_end -= 1
  }
  raw_end
}

///|
/// Validates that `chars[start..end]` is a single balanced flow sequence `[...]`
/// with properly nested brackets/braces and no unclosed quotes.
fn is_valid_inline_rules_sequence(
  chars : Array[Char],
  start : Int32,
  end : Int32,
) -> Bool {
  if start >= end || chars[start] != '[' || chars[end - 1] != ']' {
    return false
  }
  let stack : Array[Char] = []
  let mut i = start
  while i < end {
    let ch = chars[i]
    if ch == '"' && is_token_boundary(chars, i) {
      let mut closed = false
      i += 1
      while i < end {
        if chars[i] == '\\' {
          if i + 1 < end {
            i += 2
          } else {
            i += 1
          }
          continue
        }
        if chars[i] == '"' {
          closed = true
          i += 1
          break
        }
        i += 1
      }
      if !closed {
        return false
      }
      continue
    }
    if ch == '\'' && is_token_boundary(chars, i) {
      let mut closed = false
      i += 1
      while i < end {
        if chars[i] == '\'' {
          if i + 1 < end && chars[i + 1] == '\'' {
            i += 2
            continue
          }
          closed = true
          i += 1
          break
        }
        i += 1
      }
      if !closed {
        return false
      }
      continue
    }
    if ch == '[' || ch == '{' {
      if stack.length() >= MAX_INLINE_RULES_DEPTH {
        return false
      }
      stack.push(ch)
    } else if ch == ']' {
      match stack.pop() {
        Some('[') => if stack.is_empty() && i != end - 1 { return false }
        _ => return false
      }
    } else if ch == '}' {
      match stack.pop() {
        Some('{') => ()
        _ => return false
      }
    }
    i += 1
  }
  stack.is_empty()
}

///|
fn push_unique_plane1(
  diags : Array[@ir.Diagnostic],
  seen_diags : Map[String, Bool],
  code : String,
  line : Int32,
  col : Int32,
  message : String,
) -> Unit {
  let dedup_key = "\{code}:\{line}:\{col}"
  if seen_diags.contains(dedup_key) {
    return
  }
  seen_diags[dedup_key] = true
  push_plane1(diags, code, line, col, message)
}

///|
/// Scans a single config line for tab indentation, unclosed quotes at EOL, and
/// forbidden YAML features (`&`, `*`, `<<`, `!!`/`!`) outside quoted strings
/// and `#` comments.
fn scan_config_line_security(
  chars : Array[Char],
  line_no : Int32,
  diags : Array[@ir.Diagnostic],
  seen_diags : Map[String, Bool],
) -> Unit {
  let len = chars.length()
  // 1. Check leading indentation for tabs (matches strict YAML parser rules).
  let mut indent = 0
  while indent < len {
    if chars[indent] == ' ' {
      indent += 1
    } else if chars[indent] == '\t' {
      push_unique_plane1(
        diags,
        seen_diags,
        "E_YAML_TAB_INDENT",
        line_no,
        indent + 1,
        "tabs are forbidden for indentation",
      )
      break
    } else {
      break
    }
  }
  // Also reject tabs immediately after a sequence indicator `-`.
  if indent < len && chars[indent] == '-' && !is_doc_marker_chars(chars, indent) {
    let mut k = indent + 1
    while k < len {
      if chars[k] == ' ' {
        k += 1
      } else if chars[k] == '\t' {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_TAB_INDENT",
          line_no,
          k + 1,
          "tabs are forbidden for indentation",
        )
        break
      } else {
        break
      }
    }
  }

  // 2. Scan outside quotes and comments for unclosed quotes, anchors, aliases, merge keys, tags.
  let mut i = 0
  while i < len {
    let ch = chars[i]
    if ch == '"' && is_token_boundary(chars, i) {
      let quote_start = i
      let mut closed = false
      i += 1
      while i < len {
        if chars[i] == '\\' {
          if i + 1 < len {
            i += 2
          } else {
            i += 1
          }
          continue
        }
        if chars[i] == '"' {
          closed = true
          i += 1
          break
        }
        i += 1
      }
      if !closed {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_UNCLOSED_QUOTE",
          line_no,
          quote_start + 1,
          "unclosed double-quoted string",
        )
      }
      continue
    }
    if ch == '\'' && is_token_boundary(chars, i) {
      let quote_start = i
      let mut closed = false
      i += 1
      while i < len {
        if chars[i] == '\'' {
          if i + 1 < len && chars[i + 1] == '\'' {
            i += 2
            continue
          }
          closed = true
          i += 1
          break
        }
        i += 1
      }
      if !closed {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_UNCLOSED_QUOTE",
          line_no,
          quote_start + 1,
          "unclosed single-quoted string",
        )
      }
      continue
    }
    if ch == '#' && (i == 0 || is_yaml_ws(chars[i - 1])) {
      break
    }
    if is_token_boundary(chars, i) {
      if ch == '&' {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_FORBIDDEN_FEATURE",
          line_no,
          i + 1,
          "anchors ('&') are forbidden in strict YAML subset",
        )
        i += 1
        continue
      }
      if ch == '*' {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_FORBIDDEN_FEATURE",
          line_no,
          i + 1,
          "aliases ('*') are forbidden in strict YAML subset",
        )
        i += 1
        continue
      }
      if ch == '!' {
        push_unique_plane1(
          diags,
          seen_diags,
          "E_YAML_FORBIDDEN_FEATURE",
          line_no,
          i + 1,
          "tags ('!') are forbidden in strict YAML subset",
        )
        while i < len && chars[i] == '!' {
          i += 1
        }
        continue
      }
      if ch == '<' && i + 1 < len && chars[i + 1] == '<' {
        let mut k = i + 2
        while k < len && is_yaml_ws(chars[k]) {
          k += 1
        }
        if k < len && chars[k] == ':' {
          push_unique_plane1(
            diags,
            seen_diags,
            "E_YAML_FORBIDDEN_FEATURE",
            line_no,
            i + 1,
            "merge keys ('<<') are forbidden in strict YAML subset",
          )
        }
        i += 2
        continue
      }
    }
    i += 1
  }
}

///|
fn parse_nonneg_int(s : String) -> Int32? {
  if s.is_empty() {
    return None
  }
  let mut acc : Int32 = 0
  for ch in s {
    if !is_ascii_digit(ch) {
      return None
    }
    let d = digit_value(ch)
    if acc > (2_147_483_647 - d) / 10 {
      return None
    }
    acc = acc * 10 + d
  }
  Some(acc)
}

///|
fn parse_bool_scalar(s : String) -> Bool? {
  match s {
    "true" => Some(true)
    "false" => Some(false)
    _ => None
  }
}

///|
fn split_section_alternatives(raw : String) -> Array[String]? {
  let parts : Array[String] = []
  let buf = StringBuilder()
  for ch in raw {
    if ch == '|' {
      let trimmed = trim_ws(buf.to_string())
      if trimmed.is_empty() {
        return None
      }
      parts.push(trimmed)
      buf.reset()
    } else {
      buf.write_char(ch)
    }
  }
  let last = trim_ws(buf.to_string())
  if last.is_empty() {
    return None
  }
  parts.push(last)
  Some(parts)
}

///|
fn parse_sections_config(
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  diags : Array[@ir.Diagnostic],
) -> (Int32, Bool, Array[Array[String]]) {
  let mut level : Int32 = 2
  let mut ordered = true
  let required : Array[Array[String]] = []
  let entries = match val {
    @yaml.YamlValue::Mapping(kvs) => kvs
    _ => {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        val_span.line,
        val_span.col,
        "Config 'sections' must be a mapping",
      )
      return (level, ordered, required)
    }
  }
  for kv in entries {
    match kv.key {
      "level" =>
        match kv.value {
          @yaml.YamlValue::Scalar(s) =>
            match parse_nonneg_int(s) {
              Some(n) if n >= 1 && n <= 6 => level = n
              _ =>
                push_plane1(
                  diags,
                  "E_CONFIG_INVALID",
                  kv.value_span.line,
                  kv.value_span.col,
                  "Config 'sections.level' must be an integer between 1 and 6 (got '\{s}')",
                )
            }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config 'sections.level' must be an integer between 1 and 6",
            )
        }
      "ordered" =>
        match kv.value {
          @yaml.YamlValue::Scalar(s) =>
            match parse_bool_scalar(s) {
              Some(b) => ordered = b
              None =>
                push_plane1(
                  diags,
                  "E_CONFIG_INVALID",
                  kv.value_span.line,
                  kv.value_span.col,
                  "Config 'sections.ordered' must be 'true' or 'false' (got '\{s}')",
                )
            }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config 'sections.ordered' must be 'true' or 'false'",
            )
        }
      "required" =>
        match kv.value {
          @yaml.YamlValue::Sequence(items) =>
            for item in items {
              match item.value {
                @yaml.YamlValue::Scalar(s) =>
                  match split_section_alternatives(s) {
                    Some(alts) => required.push(alts)
                    None =>
                      push_plane1(
                        diags,
                        "E_CONFIG_INVALID",
                        item.span.line,
                        item.span.col,
                        "Config 'sections.required' entry '\{s}' must be non-empty (and contain no empty '|' alternatives)",
                      )
                  }
                _ =>
                  push_plane1(
                    diags,
                    "E_CONFIG_INVALID",
                    item.span.line,
                    item.span.col,
                    "Config 'sections.required' entries must be scalar strings",
                  )
              }
            }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config 'sections.required' must be a sequence of section heading strings",
            )
        }
      _ => ()
    }
  }
  (level, ordered, required)
}

///|
fn parse_fields_config(
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  diags : Array[@ir.Diagnostic],
) -> (Array[@ir.FieldSpec], Map[String, @yaml.YamlSpan]) {
  let explicit_spans : Map[String, @yaml.YamlSpan] = Map([])
  let entries = match val {
    @yaml.YamlValue::Mapping(kvs) => kvs
    _ => {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        val_span.line,
        val_span.col,
        "Config 'fields' must be a mapping",
      )
      return ([], explicit_spans)
    }
  }
  let parsed : Array[@ir.FieldSpec] = []
  let mut has_title = false
  let mut has_date = false
  for kv in entries {
    let field_name = kv.key
    if !explicit_spans.contains(field_name) {
      explicit_spans[field_name] = kv.key_span
    }
    let sub_kvs = match kv.value {
      @yaml.YamlValue::Mapping(m) => m
      _ => {
        push_plane1(
          diags,
          "E_CONFIG_INVALID",
          kv.value_span.line,
          kv.value_span.col,
          "Config 'fields.\{field_name}' must be a mapping",
        )
        continue
      }
    }
    let mut required = false
    let mut is_list = false
    let mut min_items : Int32 = 0
    for prop in sub_kvs {
      match prop.key {
        "required" =>
          match prop.value {
            @yaml.YamlValue::Scalar(s) =>
              match parse_bool_scalar(s) {
                Some(b) => required = b
                None =>
                  push_plane1(
                    diags,
                    "E_CONFIG_INVALID",
                    prop.value_span.line,
                    prop.value_span.col,
                    "Config 'fields.\{field_name}.required' must be 'true' or 'false' (got '\{s}')",
                  )
              }
            _ =>
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                prop.value_span.line,
                prop.value_span.col,
                "Config 'fields.\{field_name}.required' must be 'true' or 'false'",
              )
          }
        "type" =>
          match prop.value {
            @yaml.YamlValue::Scalar(s) => {
              let trimmed = trim_ws(s)
              if trimmed.is_empty() {
                push_plane1(
                  diags,
                  "E_CONFIG_INVALID",
                  prop.value_span.line,
                  prop.value_span.col,
                  "Config 'fields.\{field_name}.type' must be a non-empty scalar string",
                )
              } else if trimmed == "list" {
                is_list = true
              } else {
                is_list = false
              }
            }
            _ =>
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                prop.value_span.line,
                prop.value_span.col,
                "Config 'fields.\{field_name}.type' must be a scalar string",
              )
          }
        "min_items" =>
          match prop.value {
            @yaml.YamlValue::Scalar(s) =>
              match parse_nonneg_int(s) {
                Some(n) => min_items = n
                None =>
                  push_plane1(
                    diags,
                    "E_CONFIG_INVALID",
                    prop.value_span.line,
                    prop.value_span.col,
                    "Config 'fields.\{field_name}.min_items' must be a non-negative integer (got '\{s}')",
                  )
              }
            _ =>
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                prop.value_span.line,
                prop.value_span.col,
                "Config 'fields.\{field_name}.min_items' must be a non-negative integer",
              )
          }
        "one_of" => ()
        _ => ()
      }
    }
    if field_name == "title" || field_name == "date" || field_name == "status" {
      if is_list {
        push_plane1(
          diags,
          "E_CONFIG_INVALID",
          kv.value_span.line,
          kv.value_span.col,
          "Core frontmatter field '\{field_name}' must be a scalar, not a list",
        )
        continue
      }
      if field_name == "status" {
        continue
      }
      if field_name == "title" {
        has_title = true
      } else {
        has_date = true
      }
      parsed.push({
        name: field_name,
        required: true,
        is_list: false,
        min_items: 0,
      })
    } else {
      parsed.push({ name: field_name, required, is_list, min_items, })
    }
  }

  let out : Array[@ir.FieldSpec] = []
  if !has_title {
    out.push({ name: "title", required: true, is_list: false, min_items: 0, })
  }
  if !has_date {
    out.push({ name: "date", required: true, is_list: false, min_items: 0, })
  }
  for spec in parsed {
    out.push(spec)
  }
  (out, explicit_spans)
}

///|
fn parse_edges_config(
  val : @yaml.YamlValue,
  val_span : @yaml.YamlSpan,
  diags : Array[@ir.Diagnostic],
) -> (Array[String], Map[String, @yaml.YamlSpan]) {
  let edge_spans : Map[String, @yaml.YamlSpan] = Map([])
  let items = match val {
    @yaml.YamlValue::Sequence(seq) => seq
    _ => {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        val_span.line,
        val_span.col,
        "Config 'edges' must be a sequence of edge mappings",
      )
      return ([], edge_spans)
    }
  }
  let edge_keys : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  for item in items {
    let kvs = match item.value {
      @yaml.YamlValue::Mapping(m) => m
      _ => {
        push_plane1(
          diags,
          "E_CONFIG_INVALID",
          item.span.line,
          item.span.col,
          "Each entry in config 'edges' must be a mapping",
        )
        continue
      }
    }
    let mut key_opt : String? = None
    let mut has_key = false
    let mut name_opt : String? = None
    let mut has_name = false
    for kv in kvs {
      if kv.key == "key" {
        has_key = true
        match kv.value {
          @yaml.YamlValue::Scalar(s) => {
            let trimmed = trim_ws(s)
            if trimmed.is_empty() {
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                kv.value_span.line,
                kv.value_span.col,
                "Config edge 'key' must be a non-empty string",
              )
            } else {
              key_opt = Some(trimmed)
            }
          }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config edge 'key' must be a scalar string",
            )
        }
      } else if kv.key == "name" {
        has_name = true
        match kv.value {
          @yaml.YamlValue::Scalar(s) => {
            let trimmed = trim_ws(s)
            if trimmed.is_empty() {
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                kv.value_span.line,
                kv.value_span.col,
                "Config edge 'name' must be a non-empty string",
              )
            } else {
              name_opt = Some(trimmed)
            }
          }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config edge 'name' must be a scalar string",
            )
        }
      }
    }
    let resolved = if has_key {
      key_opt
    } else if has_name {
      name_opt
    } else {
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        item.span.line,
        item.span.col,
        "Config edge mapping must specify 'key' or 'name'",
      )
      None
    }
    match resolved {
      Some(edge_key) =>
        if edge_key == "title" || edge_key == "date" || edge_key == "status" {
          push_plane1(
            diags,
            "E_CONFIG_INVALID",
            item.span.line,
            item.span.col,
            "Reserved core frontmatter key '\{edge_key}' cannot be declared in config 'edges'",
          )
        } else if seen.contains(edge_key) {
          push_plane1(
            diags,
            "E_CONFIG_INVALID",
            item.span.line,
            item.span.col,
            "Duplicate edge key '\{edge_key}' in config 'edges'",
          )
        } else {
          seen[edge_key] = true
          edge_keys.push(edge_key)
          edge_spans[edge_key] = item.span
        }
      None => ()
    }
  }
  (edge_keys, edge_spans)
}

///|
/// Parses a `docdag.yaml` configuration string into a validated `CorpusSchema`.
///
/// Safely skips the top-level `rules:` block (which may contain flow mappings)
/// while preserving exact 1-based line numbers for all subsequent keys and
/// rejecting tab indentation, anchors, aliases, merge keys, tags, and inputs
/// over 4 MiB Fail-Closed.
pub fn parse_docdag_schema(
  config_yaml : String,
) -> Result[@ir.CorpusSchema, Array[@ir.Diagnostic]] {
  if config_yaml.length() > MAX_INPUT_CODE_UNITS {
    return Err([
      @ir.Diagnostic::new(
        "E_INPUT_TOO_LARGE",
        @ir.Plane::Plane1,
        1,
        1,
        "Config input exceeds maximum allowed size of \{MAX_INPUT_CODE_UNITS} code units (got \{config_yaml.length()})",
      ),
    ])
  }

  let lines = split_document_lines(config_yaml)
  let diags : Array[@ir.Diagnostic] = []
  let seen_diags : Map[String, Bool] = Map([])
  let filtered_lines : Array[String] = []

  let mut in_rules = false
  let mut seen_rules = false
  for idx, line in lines {
    let line_no = idx + 1
    let chars = string_to_chars(line)
    scan_config_line_security(chars, line_no, diags, seen_diags)

    if in_rules {
      if is_comment_or_blank_chars(chars) {
        filtered_lines.push("")
        continue
      }
      if chars.length() > 0 && is_yaml_ws(chars[0]) {
        filtered_lines.push("")
        continue
      }
      if is_seq_line_at_col0(chars) {
        filtered_lines.push("")
        continue
      }
      in_rules = false
    }

    match match_top_level_rules_key(chars) {
      Some(RulesKeyMatch::BlockOnly) => {
        if seen_rules {
          push_unique_plane1(
            diags, seen_diags, "E_YAML_DUPLICATE_KEY", line_no, 1, "duplicate mapping key 'rules'",
          )
        } else {
          seen_rules = true
        }
        filtered_lines.push("")
        in_rules = true
      }
      Some(RulesKeyMatch::InlineValue(val_start)) => {
        if seen_rules {
          push_unique_plane1(
            diags, seen_diags, "E_YAML_DUPLICATE_KEY", line_no, 1, "duplicate mapping key 'rules'",
          )
        } else {
          seen_rules = true
        }
        let val_end = strip_inline_comment_end(chars, val_start)
        if val_start < val_end &&
          (chars[val_start] == '|' || chars[val_start] == '>') {
          let ind = chars[val_start]
          push_unique_plane1(
            diags,
            seen_diags,
            "E_YAML_FORBIDDEN_FEATURE",
            line_no,
            val_start + 1,
            "block scalars ('\{ind}') are forbidden in strict YAML subset",
          )
          filtered_lines.push("")
          in_rules = true
        } else {
          if !is_valid_inline_rules_sequence(chars, val_start, val_end) {
            push_unique_plane1(
              diags,
              seen_diags,
              "E_CONFIG_INVALID",
              line_no,
              val_start + 1,
              "Config 'rules' inline value must be a single-line flow sequence '[...]'",
            )
          }
          filtered_lines.push("")
        }
      }
      None => filtered_lines.push(line)
    }
  }

  let filtered = join_lines(filtered_lines, 0, filtered_lines.length())
  let root = match
    @yaml.parse_yaml(
      filtered,
      base_line=1,
      base_col=1,
      allow_flow_mappings=true,
    ) {
    Err(errs) => {
      for err in errs {
        push_unique_plane1(
          diags,
          seen_diags,
          err.code,
          err.span.line,
          err.span.col,
          err.message,
        )
      }
      return Err(@ir.sort_diagnostics(diags))
    }
    Ok(node) => node
  }

  let kvs = match root.value {
    @yaml.YamlValue::Mapping(entries) => entries
    _ => {
      push_plane1(
        diags,
        "E_CONFIG_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "DocDag configuration must be a top-level YAML mapping",
      )
      return Err(@ir.sort_diagnostics(diags))
    }
  }
  if !kvs.is_empty() && root.span.col != 1 {
    push_unique_plane1(
      diags,
      seen_diags,
      "E_YAML_BAD_INDENT",
      root.span.line,
      root.span.col,
      "Top-level DocDag configuration keys must start at column 1",
    )
    return Err(@ir.sort_diagnostics(diags))
  }

  let mut id_width : Int32 = 6
  let mut status_values : Array[String] = [
    "proposed", "accepted", "superseded", "withdrawn",
  ]
  let mut field_specs : Array[@ir.FieldSpec] = [
    { name: "title", required: true, is_list: false, min_items: 0, },
    { name: "date", required: true, is_list: false, min_items: 0, },
    { name: "tags", required: false, is_list: true, min_items: 0, },
  ]
  let mut explicit_field_spans : Map[String, @yaml.YamlSpan] = Map([])
  let mut edge_keys : Array[String] = ["depends-on", "supersedes"]
  let mut explicit_edge_spans : Map[String, @yaml.YamlSpan] = Map([])
  let mut section_level : Int32 = 2
  let mut sections_ordered = true
  let mut required_sections : Array[Array[String]] = []

  for kv in kvs {
    match kv.key {
      "preset" =>
        match kv.value {
          @yaml.YamlValue::Scalar("adr") => ()
          @yaml.YamlValue::Scalar(other) =>
            push_plane1(
              diags,
              "E_CONFIG_UNSUPPORTED_PRESET",
              kv.value_span.line,
              kv.value_span.col,
              "Unsupported DocDag preset '\{other}': only 'adr' is supported",
            )
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_UNSUPPORTED_PRESET",
              kv.value_span.line,
              kv.value_span.col,
              "Unsupported DocDag preset: expected scalar 'adr'",
            )
        }
      "id_width" =>
        match kv.value {
          @yaml.YamlValue::Scalar(s) =>
            match parse_nonneg_int(s) {
              Some(w) if w >= 1 && w <= 12 => id_width = w
              _ =>
                push_plane1(
                  diags,
                  "E_CONFIG_INVALID",
                  kv.value_span.line,
                  kv.value_span.col,
                  "Config 'id_width' must be an integer between 1 and 12 (got '\{s}')",
                )
            }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config 'id_width' must be an integer between 1 and 12",
            )
        }
      "status_values" =>
        match kv.value {
          @yaml.YamlValue::Sequence(items) =>
            if items.is_empty() {
              push_plane1(
                diags,
                "E_CONFIG_INVALID",
                kv.value_span.line,
                kv.value_span.col,
                "Config 'status_values' must be a non-empty sequence of non-empty strings",
              )
            } else {
              let parsed_statuses : Array[String] = []
              for item in items {
                match item.value {
                  @yaml.YamlValue::Scalar(s) => {
                    let trimmed = trim_ws(s)
                    if trimmed.is_empty() {
                      push_plane1(
                        diags,
                        "E_CONFIG_INVALID",
                        item.span.line,
                        item.span.col,
                        "Config 'status_values' entries must be non-empty strings",
                      )
                    } else {
                      parsed_statuses.push(trimmed)
                    }
                  }
                  _ =>
                    push_plane1(
                      diags,
                      "E_CONFIG_INVALID",
                      item.span.line,
                      item.span.col,
                      "Config 'status_values' entries must be scalar strings",
                    )
                }
              }
              status_values = parsed_statuses
            }
          _ =>
            push_plane1(
              diags,
              "E_CONFIG_INVALID",
              kv.value_span.line,
              kv.value_span.col,
              "Config 'status_values' must be a non-empty sequence of non-empty strings",
            )
        }
      "sections" => {
        let (lvl, ord, reqs) = parse_sections_config(
          kv.value,
          kv.value_span,
          diags,
        )
        section_level = lvl
        sections_ordered = ord
        required_sections = reqs
      }
      "fields" => {
        let (parsed_specs, field_spans) = parse_fields_config(
          kv.value,
          kv.value_span,
          diags,
        )
        field_specs = parsed_specs
        explicit_field_spans = field_spans
      }
      "edges" => {
        let (parsed_edges, edge_spans) = parse_edges_config(
          kv.value,
          kv.value_span,
          diags,
        )
        edge_keys = parsed_edges
        explicit_edge_spans = edge_spans
      }
      "dir"
      | "filename"
      | "template"
      | "acyclic_union"
      | "references"
      | "structural"
      | "rules" => ()
      _ => ()
    }
  }

  let field_name_set : Map[String, Bool] = Map([])
  for spec in field_specs {
    field_name_set[spec.name] = true
  }
  for edge_key in edge_keys {
    if field_name_set.contains(edge_key) {
      let span : @yaml.YamlSpan = match explicit_edge_spans.get(edge_key) {
        Some(sp) => sp
        None =>
          match explicit_field_spans.get(edge_key) {
            Some(sp) => sp
            None => { line: 1, col: 1, }
          }
      }
      push_plane1(
        diags,
        "E_CONFIG_INVALID",
        span.line,
        span.col,
        "Frontmatter key '\{edge_key}' cannot be declared in both 'fields' and 'edges'",
      )
    }
  }

  if !diags.is_empty() {
    return Err(@ir.sort_diagnostics(diags))
  }
  Ok({
    id_width,
    status_values,
    field_specs,
    edge_keys,
    section_level,
    sections_ordered,
    required_sections,
    from_config: true,
  })
}
