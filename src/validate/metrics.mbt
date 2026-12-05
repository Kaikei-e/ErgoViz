///|
const MAX_METRICS_BREAKDOWN : Int32 = 16

///|
const MAX_METRICS_BARS : Int32 = 32

///|
const MAX_METRIC_INT : Int64 = 1_000_000_000L

///|
const MAX_METRIC_MILLI : Int64 = 1_000_000_000_000L

///|
fn trim_ascii_spaces(s : String) -> String {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  let len = chars.length()
  let mut start = 0
  while start < len && chars[start] == ' ' {
    start += 1
  }
  let mut end = len
  while end > start && chars[end - 1] == ' ' {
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
/// Parses a strict non-negative ASCII fixed-point decimal (`^\d+(?:\.\d{1,3})?$`,
/// value `0..=1_000_000_000`) into exact `Int64` milli-units without floating-point math.
fn parse_decimal_milli(raw : String) -> Int64? {
  let trimmed = trim_ascii_spaces(raw)
  if trimmed.is_empty() {
    return None
  }
  let mut int_part : Int64 = 0L
  let mut int_digits : Int32 = 0
  let mut seen_dot = false
  let mut frac_part : Int64 = 0L
  let mut frac_digits : Int32 = 0
  for ch in trimmed {
    if ch == '.' {
      if seen_dot || int_digits == 0 {
        return None
      }
      seen_dot = true
    } else if is_ascii_digit(ch) {
      let d = digit_value(ch).to_int64()
      if !seen_dot {
        int_digits += 1
        int_part = int_part * 10L + d
        if int_part > MAX_METRIC_INT {
          return None
        }
      } else {
        if frac_digits >= 3 {
          return None
        }
        frac_digits += 1
        frac_part = frac_part * 10L + d
      }
    } else {
      return None
    }
  }
  if int_digits == 0 || (seen_dot && frac_digits == 0) {
    return None
  }
  let frac_milli = match frac_digits {
    0 => 0L
    1 => frac_part * 100L
    2 => frac_part * 10L
    _ => frac_part
  }
  let total = int_part * 1000L + frac_milli
  if total > MAX_METRIC_MILLI {
    None
  } else {
    Some(total)
  }
}

///|
fn parse_metric_decimal_kv(
  kv : @yaml.YamlKeyValue,
  context : String,
  diags : Array[@ir.Diagnostic],
) -> (Int64, String)? {
  match kv.value {
    @yaml.YamlValue::Scalar(raw) => {
      let trimmed = trim_ascii_spaces(raw)
      match parse_decimal_milli(trimmed) {
        Some(milli) => Some((milli, trimmed))
        None => {
          push_plane1(
            diags,
            "E_METRICS_INVALID_NUMBER",
            kv.value_span.line,
            kv.value_span.col,
            "Invalid decimal number '\{raw}' in \{context}: expected non-negative decimal with up to 3 fractional digits in 0..=1000000000",
          )
          None
        }
      }
    }
    _ => {
      push_plane1(
        diags,
        "E_METRICS_INVALID_NUMBER",
        kv.value_span.line,
        kv.value_span.col,
        "Expected non-negative decimal scalar in \{context}",
      )
      None
    }
  }
}

///|
fn parse_metric_tone_kv(
  kv : @yaml.YamlKeyValue,
  context : String,
  diags : Array[@ir.Diagnostic],
) -> @ir.MetricTone? {
  match kv.value {
    @yaml.YamlValue::Scalar(raw) =>
      match @ir.MetricTone::parse(raw) {
        Some(tone) => Some(tone)
        None => {
          push_plane1(
            diags,
            "E_METRICS_INVALID_TONE",
            kv.value_span.line,
            kv.value_span.col,
            "Invalid tone '\{raw}' in \{context}: expected ok, warn, danger, accent, or neutral",
          )
          None
        }
      }
    _ => {
      push_plane1(
        diags,
        "E_METRICS_INVALID_TONE",
        kv.value_span.line,
        kv.value_span.col,
        "Tone in \{context} must be a scalar token",
      )
      None
    }
  }
}

///|
fn validate_metrics(
  body : String,
  content_span : @ir.Span,
  fence_span : @ir.Span,
  diags : Array[@ir.Diagnostic],
) -> @ir.MetricsBlock? {
  let root = match
    @yaml.parse_yaml(
      body,
      base_line=content_span.line,
      base_col=content_span.col,
    ) {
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
        "E_METRICS_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "ev-metrics block must be a top-level YAML mapping",
      )
      return None
    }
  }

  let before_errs = diags.length()
  let mut title_kv : @yaml.YamlKeyValue? = None
  let mut unit_kv : @yaml.YamlKeyValue? = None
  let mut breakdown_kv : @yaml.YamlKeyValue? = None
  let mut bars_kv : @yaml.YamlKeyValue? = None
  let mut threshold_kv : @yaml.YamlKeyValue? = None

  for kv in kvs {
    match kv.key {
      "title" => title_kv = Some(kv)
      "unit" => unit_kv = Some(kv)
      "breakdown" => breakdown_kv = Some(kv)
      "bars" => bars_kv = Some(kv)
      "threshold" => threshold_kv = Some(kv)
      _ =>
        push_plane1(
          diags,
          "E_METRICS_UNKNOWN_KEY",
          kv.key_span.line,
          kv.key_span.col,
          "Unknown key '\{kv.key}' in ev-metrics block (allowed: title, unit, breakdown, bars, threshold)",
        )
    }
  }

  // 1. Validate `title` (required non-empty trimmed scalar).
  let mut title_str = ""
  match title_kv {
    None =>
      push_plane1(
        diags,
        "E_METRICS_MISSING_TITLE",
        root.span.line,
        root.span.col,
        "Missing required key 'title' in ev-metrics block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Scalar(raw) => {
          let trimmed = trim_ws(raw)
          if trimmed.is_empty() {
            push_plane1(
              diags,
              "E_METRICS_INVALID_TITLE",
              kv.value_span.line,
              kv.value_span.col,
              "ev-metrics 'title' must be a non-empty string",
            )
          } else {
            title_str = trimmed
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_METRICS_INVALID_TITLE",
            kv.value_span.line,
            kv.value_span.col,
            "ev-metrics 'title' must be a scalar string",
          )
      }
  }

  // 2. Validate `unit` (optional non-empty trimmed scalar).
  let mut unit_opt : String? = None
  match unit_kv {
    None => ()
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Scalar(raw) => {
          let trimmed = trim_ws(raw)
          if trimmed.is_empty() {
            push_plane1(
              diags,
              "E_METRICS_INVALID_UNIT",
              kv.value_span.line,
              kv.value_span.col,
              "ev-metrics 'unit' must be a non-empty string when provided",
            )
          } else {
            unit_opt = Some(trimmed)
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_METRICS_INVALID_UNIT",
            kv.value_span.line,
            kv.value_span.col,
            "ev-metrics 'unit' must be a scalar string",
          )
      }
  }

  // 3. Validate `breakdown` (optional sequence of 1..=16 items; sum > 0).
  let breakdown : Array[@ir.BreakdownItem] = []
  let mut breakdown_empty = false
  match breakdown_kv {
    None => ()
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(items) =>
          if items.is_empty() {
            breakdown_empty = true
            push_plane1(
              diags,
              "E_METRICS_INVALID_BREAKDOWN",
              kv.value_span.line,
              kv.value_span.col,
              "ev-metrics 'breakdown' must contain at least 1 item",
            )
          } else {
            if items.length() > MAX_METRICS_BREAKDOWN {
              push_plane1(
                diags,
                "E_METRICS_TOO_LARGE",
                kv.value_span.line,
                kv.value_span.col,
                "ev-metrics 'breakdown' exceeds maximum of \{MAX_METRICS_BREAKDOWN} items (got \{items.length()})",
              )
            }
            let before_items = diags.length()
            let mut has_positive = false
            for item_node in items {
              match item_node.value {
                @yaml.YamlValue::Mapping(i_kvs) => {
                  let item_before = diags.length()
                  let mut has_label = false
                  let mut label_str = ""
                  let mut value_opt : (Int64, String)? = None
                  let mut has_value = false
                  let mut tone : @ir.MetricTone = @ir.MetricTone::Neutral
                  for ikv in i_kvs {
                    match ikv.key {
                      "label" => {
                        has_label = true
                        match ikv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            if trimmed.is_empty() {
                              push_plane1(
                                diags,
                                "E_METRICS_INVALID_BREAKDOWN",
                                ikv.value_span.line,
                                ikv.value_span.col,
                                "ev-metrics breakdown 'label' must be a non-empty string",
                              )
                            } else {
                              label_str = trimmed
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_METRICS_INVALID_BREAKDOWN",
                              ikv.value_span.line,
                              ikv.value_span.col,
                              "ev-metrics breakdown 'label' must be a scalar string",
                            )
                        }
                      }
                      "value" => {
                        has_value = true
                        value_opt = parse_metric_decimal_kv(
                          ikv, "ev-metrics breakdown 'value'", diags,
                        )
                      }
                      "tone" =>
                        match
                          parse_metric_tone_kv(
                            ikv, "ev-metrics breakdown", diags,
                          ) {
                          Some(parsed_tone) => tone = parsed_tone
                          None => ()
                        }
                      _ =>
                        push_plane1(
                          diags,
                          "E_METRICS_UNKNOWN_KEY",
                          ikv.key_span.line,
                          ikv.key_span.col,
                          "Unknown key '\{ikv.key}' in ev-metrics breakdown item (allowed: label, value, tone)",
                        )
                    }
                  }
                  if !has_label {
                    push_plane1(
                      diags,
                      "E_METRICS_INVALID_BREAKDOWN",
                      item_node.span.line,
                      item_node.span.col,
                      "Missing required key 'label' in ev-metrics breakdown item",
                    )
                  }
                  if !has_value {
                    push_plane1(
                      diags,
                      "E_METRICS_INVALID_BREAKDOWN",
                      item_node.span.line,
                      item_node.span.col,
                      "Missing required key 'value' in ev-metrics breakdown item",
                    )
                  }
                  if diags.length() == item_before {
                    match value_opt {
                      Some((value_milli, raw_value)) => {
                        if value_milli > 0L {
                          has_positive = true
                        }
                        breakdown.push({
                          label: label_str,
                          value_milli,
                          raw_value,
                          tone,
                        })
                      }
                      None => ()
                    }
                  }
                }
                _ =>
                  push_plane1(
                    diags,
                    "E_METRICS_INVALID_BREAKDOWN",
                    item_node.span.line,
                    item_node.span.col,
                    "Each entry in ev-metrics 'breakdown' must be a mapping with 'label' and 'value'",
                  )
              }
            }
            if diags.length() == before_items && !has_positive {
              push_plane1(
                diags,
                "E_METRICS_INVALID_BREAKDOWN",
                kv.value_span.line,
                kv.value_span.col,
                "ev-metrics 'breakdown' values must sum to greater than 0",
              )
            }
          }
        _ =>
          push_plane1(
            diags,
            "E_METRICS_INVALID_BREAKDOWN",
            kv.value_span.line,
            kv.value_span.col,
            "ev-metrics 'breakdown' must be a sequence of breakdown mappings",
          )
      }
  }

  // 4. Validate `bars` (optional sequence of 1..=32 items).
  let bars : Array[@ir.MetricBarItem] = []
  let mut bars_empty = false
  match bars_kv {
    None => ()
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(items) =>
          if items.is_empty() {
            bars_empty = true
            push_plane1(
              diags,
              "E_METRICS_INVALID_BARS",
              kv.value_span.line,
              kv.value_span.col,
              "ev-metrics 'bars' must contain at least 1 item",
            )
          } else {
            if items.length() > MAX_METRICS_BARS {
              push_plane1(
                diags,
                "E_METRICS_TOO_LARGE",
                kv.value_span.line,
                kv.value_span.col,
                "ev-metrics 'bars' exceeds maximum of \{MAX_METRICS_BARS} items (got \{items.length()})",
              )
            }
            for item_node in items {
              match item_node.value {
                @yaml.YamlValue::Mapping(i_kvs) => {
                  let item_before = diags.length()
                  let mut has_label = false
                  let mut label_str = ""
                  let mut val_kv : @yaml.YamlKeyValue? = None
                  let mut min_kv : @yaml.YamlKeyValue? = None
                  let mut max_kv : @yaml.YamlKeyValue? = None
                  let mut note_opt : String? = None
                  let mut tone : @ir.MetricTone = @ir.MetricTone::Accent
                  for ikv in i_kvs {
                    match ikv.key {
                      "label" => {
                        has_label = true
                        match ikv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            if trimmed.is_empty() {
                              push_plane1(
                                diags,
                                "E_METRICS_INVALID_BARS",
                                ikv.value_span.line,
                                ikv.value_span.col,
                                "ev-metrics bar 'label' must be a non-empty string",
                              )
                            } else {
                              label_str = trimmed
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_METRICS_INVALID_BARS",
                              ikv.value_span.line,
                              ikv.value_span.col,
                              "ev-metrics bar 'label' must be a scalar string",
                            )
                        }
                      }
                      "value" => val_kv = Some(ikv)
                      "min" => min_kv = Some(ikv)
                      "max" => max_kv = Some(ikv)
                      "note" =>
                        match ikv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            note_opt = if trimmed.is_empty() {
                              None
                            } else {
                              Some(trimmed)
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_METRICS_INVALID_BARS",
                              ikv.value_span.line,
                              ikv.value_span.col,
                              "ev-metrics bar 'note' must be a scalar string",
                            )
                        }
                      "tone" =>
                        match
                          parse_metric_tone_kv(ikv, "ev-metrics bar", diags) {
                          Some(parsed_tone) => tone = parsed_tone
                          None => ()
                        }
                      _ =>
                        push_plane1(
                          diags,
                          "E_METRICS_UNKNOWN_KEY",
                          ikv.key_span.line,
                          ikv.key_span.col,
                          "Unknown key '\{ikv.key}' in ev-metrics bar item (allowed: label, value, min, max, note, tone)",
                        )
                    }
                  }
                  if !has_label {
                    push_plane1(
                      diags,
                      "E_METRICS_INVALID_BARS",
                      item_node.span.line,
                      item_node.span.col,
                      "Missing required key 'label' in ev-metrics bar item",
                    )
                  }
                  let bar_value : @ir.MetricBarValue? = match
                    (val_kv, min_kv, max_kv) {
                    (Some(vkv), None, None) =>
                      match
                        parse_metric_decimal_kv(
                          vkv, "ev-metrics bar 'value'", diags,
                        ) {
                        Some((value_milli, raw)) =>
                          Some(@ir.MetricBarValue::Single(value_milli~, raw~))
                        None => None
                      }
                    (None, Some(mn_kv), Some(mx_kv)) => {
                      let parsed_min = parse_metric_decimal_kv(
                        mn_kv, "ev-metrics bar 'min'", diags,
                      )
                      let parsed_max = parse_metric_decimal_kv(
                        mx_kv, "ev-metrics bar 'max'", diags,
                      )
                      match (parsed_min, parsed_max) {
                        (Some((min_milli, raw_min)), Some((max_milli, raw_max))) =>
                          if min_milli > max_milli {
                            push_plane1(
                              diags,
                              "E_METRICS_INVALID_RANGE",
                              mn_kv.value_span.line,
                              mn_kv.value_span.col,
                              "ev-metrics bar 'min' (\{raw_min}) must not exceed 'max' (\{raw_max})",
                            )
                            None
                          } else {
                            Some(
                              @ir.MetricBarValue::Range(
                                min_milli~,
                                max_milli~,
                                raw_min~,
                                raw_max~,
                              ),
                            )
                          }
                        _ => None
                      }
                    }
                    (Some(_), _, _) => {
                      push_plane1(
                        diags,
                        "E_METRICS_INVALID_RANGE",
                        item_node.span.line,
                        item_node.span.col,
                        "ev-metrics bar cannot mix 'value' with 'min'/'max'",
                      )
                      None
                    }
                    (None, Some(_), None) | (None, None, Some(_)) => {
                      push_plane1(
                        diags,
                        "E_METRICS_INVALID_RANGE",
                        item_node.span.line,
                        item_node.span.col,
                        "ev-metrics range bar requires both 'min' and 'max'",
                      )
                      None
                    }
                    (None, None, None) => {
                      push_plane1(
                        diags,
                        "E_METRICS_INVALID_BARS",
                        item_node.span.line,
                        item_node.span.col,
                        "ev-metrics bar requires either 'value' or both 'min' and 'max'",
                      )
                      None
                    }
                  }
                  if diags.length() == item_before {
                    match bar_value {
                      Some(value) =>
                        bars.push({
                          label: label_str,
                          value,
                          note: note_opt,
                          tone,
                        })
                      None => ()
                    }
                  }
                }
                _ =>
                  push_plane1(
                    diags,
                    "E_METRICS_INVALID_BARS",
                    item_node.span.line,
                    item_node.span.col,
                    "Each entry in ev-metrics 'bars' must be a mapping",
                  )
              }
            }
          }
        _ =>
          push_plane1(
            diags,
            "E_METRICS_INVALID_BARS",
            kv.value_span.line,
            kv.value_span.col,
            "ev-metrics 'bars' must be a sequence of bar mappings",
          )
      }
  }

  // 5. Require at least one of `breakdown` or `bars` to be present and non-empty.
  if (breakdown_kv is None || breakdown_empty) &&
    (bars_kv is None || bars_empty) {
    push_plane1(
      diags,
      "E_METRICS_EMPTY_DATA",
      root.span.line,
      root.span.col,
      "ev-metrics block must contain at least one non-empty 'breakdown' or 'bars' sequence",
    )
  }

  // 6. Validate optional `threshold` (requires `bars` to be present).
  let mut threshold_opt : @ir.MetricThreshold? = None
  match threshold_kv {
    None => ()
    Some(kv) => {
      let thr_before = diags.length()
      if bars_kv is None || bars_empty {
        push_plane1(
          diags,
          "E_METRICS_INVALID_THRESHOLD",
          kv.key_span.line,
          kv.key_span.col,
          "'threshold' requires 'bars' to be present",
        )
      }
      match kv.value {
        @yaml.YamlValue::Mapping(t_kvs) => {
          let mut has_value = false
          let mut value_opt : (Int64, String)? = None
          let mut label_opt : String? = None
          for tkv in t_kvs {
            match tkv.key {
              "value" => {
                has_value = true
                match
                  parse_metric_decimal_kv(
                    tkv, "ev-metrics threshold 'value'", diags,
                  ) {
                  Some((vm, raw)) =>
                    if vm <= 0L {
                      push_plane1(
                        diags,
                        "E_METRICS_INVALID_THRESHOLD",
                        tkv.value_span.line,
                        tkv.value_span.col,
                        "ev-metrics threshold 'value' must be greater than 0",
                      )
                    } else {
                      value_opt = Some((vm, raw))
                    }
                  None => ()
                }
              }
              "label" =>
                match tkv.value {
                  @yaml.YamlValue::Scalar(raw) => {
                    let trimmed = trim_ws(raw)
                    label_opt = if trimmed.is_empty() {
                      None
                    } else {
                      Some(trimmed)
                    }
                  }
                  _ =>
                    push_plane1(
                      diags,
                      "E_METRICS_INVALID_THRESHOLD",
                      tkv.value_span.line,
                      tkv.value_span.col,
                      "ev-metrics threshold 'label' must be a scalar string",
                    )
                }
              _ =>
                push_plane1(
                  diags,
                  "E_METRICS_UNKNOWN_KEY",
                  tkv.key_span.line,
                  tkv.key_span.col,
                  "Unknown key '\{tkv.key}' in ev-metrics threshold (allowed: value, label)",
                )
            }
          }
          if !has_value {
            push_plane1(
              diags,
              "E_METRICS_INVALID_THRESHOLD",
              kv.value_span.line,
              kv.value_span.col,
              "Missing required key 'value' in ev-metrics threshold",
            )
          }
          if diags.length() == thr_before {
            match value_opt {
              Some((value_milli, raw_value)) =>
                threshold_opt = Some({
                  value_milli,
                  raw_value,
                  label: label_opt,
                })
              None => ()
            }
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_METRICS_INVALID_THRESHOLD",
            kv.value_span.line,
            kv.value_span.col,
            "ev-metrics 'threshold' must be a mapping with 'value'",
          )
      }
    }
  }

  if diags.length() > before_errs {
    return None
  }
  Some({
    title: title_str,
    unit: unit_opt,
    breakdown,
    bars,
    threshold: threshold_opt,
    span: fence_span,
  })
}
