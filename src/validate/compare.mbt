///|
fn validate_compare(
  body : String,
  content_span : @ir.Span,
  fence_span : @ir.Span,
  diags : Array[@ir.Diagnostic],
) -> @ir.CompareBlock? {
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
        "E_COMPARE_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "ev-compare block must be a top-level YAML mapping",
      )
      return None
    }
  }

  let before_errs = diags.length()
  let mut options_kv : @yaml.YamlKeyValue? = None
  let mut criteria_kv : @yaml.YamlKeyValue? = None
  let mut verdict_kv : @yaml.YamlKeyValue? = None

  for kv in kvs {
    match kv.key {
      "options" => options_kv = Some(kv)
      "criteria" => criteria_kv = Some(kv)
      "verdict" => verdict_kv = Some(kv)
      _ =>
        push_plane1(
          diags,
          "E_COMPARE_UNKNOWN_KEY",
          kv.key_span.line,
          kv.key_span.col,
          "Unknown key '\{kv.key}' in ev-compare block (allowed: options, criteria, verdict)",
        )
    }
  }

  // 1. Validate `options`.
  let options : Array[@ir.CompareOption] = []
  let option_keys : Array[String] = []
  let mut options_is_mapping = false
  match options_kv {
    None =>
      push_plane1(
        diags,
        "E_COMPARE_MISSING_KEY",
        root.span.line,
        root.span.col,
        "Missing required key 'options' in ev-compare block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Mapping(opt_kvs) => {
          options_is_mapping = true
          if opt_kvs.length() < 2 {
            push_plane1(
              diags,
              "E_COMPARE_TOO_FEW_OPTIONS",
              kv.value_span.line,
              kv.value_span.col,
              "ev-compare 'options' must declare at least 2 options",
            )
          }
          for okv in opt_kvs {
            let key_trimmed = trim_ws(okv.key)
            if key_trimmed.is_empty() {
              push_plane1(
                diags,
                "E_COMPARE_INVALID_OPTION",
                okv.key_span.line,
                okv.key_span.col,
                "Option key in ev-compare must be non-empty",
              )
            }
            option_keys.push(okv.key)
            match okv.value {
              @yaml.YamlValue::Scalar(label_raw) => {
                let label = trim_ws(label_raw)
                if label.is_empty() {
                  push_plane1(
                    diags,
                    "E_COMPARE_INVALID_OPTION",
                    okv.value_span.line,
                    okv.value_span.col,
                    "Option label for '\{okv.key}' must be non-empty",
                  )
                } else if !key_trimmed.is_empty() {
                  options.push({ key: okv.key, label, })
                }
              }
              _ =>
                push_plane1(
                  diags,
                  "E_COMPARE_INVALID_OPTION",
                  okv.value_span.line,
                  okv.value_span.col,
                  "Option value for '\{okv.key}' must be a scalar label string",
                )
            }
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_COMPARE_INVALID_OPTION",
            kv.value_span.line,
            kv.value_span.col,
            "ev-compare 'options' must be a mapping of key to display label",
          )
      }
  }

  // 2. Validate `criteria`.
  let criteria : Array[@ir.CompareCriterion] = []
  let seen_criteria : Map[String, Bool] = Map([])
  let expected_cols = option_keys.length()
  match criteria_kv {
    None =>
      push_plane1(
        diags,
        "E_COMPARE_MISSING_KEY",
        root.span.line,
        root.span.col,
        "Missing required key 'criteria' in ev-compare block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(crit_nodes) =>
          if crit_nodes.is_empty() {
            push_plane1(
              diags,
              "E_COMPARE_EMPTY_CRITERIA",
              kv.value_span.line,
              kv.value_span.col,
              "ev-compare 'criteria' must contain at least one criterion",
            )
          } else {
            for c_node in crit_nodes {
              match c_node.value {
                @yaml.YamlValue::Mapping(c_kvs) if c_kvs.length() == 1 => {
                  let c_kv = c_kvs[0]
                  let crit_name = trim_ws(c_kv.key)
                  if crit_name.is_empty() {
                    push_plane1(
                      diags,
                      "E_COMPARE_INVALID_CRITERION",
                      c_kv.key_span.line,
                      c_kv.key_span.col,
                      "Criterion name in ev-compare must be non-empty",
                    )
                  } else if seen_criteria.contains(crit_name) {
                    push_plane1(
                      diags,
                      "E_COMPARE_DUPLICATE_CRITERION",
                      c_kv.key_span.line,
                      c_kv.key_span.col,
                      "Duplicate criterion name '\{crit_name}' in ev-compare block",
                    )
                  } else {
                    seen_criteria[crit_name] = true
                  }
                  match c_kv.value {
                    @yaml.YamlValue::Sequence(rating_nodes) => {
                      if options_is_mapping &&
                        rating_nodes.length() != expected_cols {
                        push_plane1(
                          diags,
                          "E_COMPARE_COL_MISMATCH",
                          c_kv.value_span.line,
                          c_kv.value_span.col,
                          "Criterion '\{crit_name}' has \{rating_nodes.length()} ratings, expected \{expected_cols} to match options",
                        )
                      }
                      let ratings : Array[@ir.CompareRating] = []
                      for r_node in rating_nodes {
                        match r_node.value {
                          @yaml.YamlValue::Scalar(raw_rating) =>
                            match @ir.CompareRating::parse(raw_rating) {
                              Some(r) => ratings.push(r)
                              None =>
                                push_plane1(
                                  diags,
                                  "E_COMPARE_INVALID_RATING",
                                  r_node.span.line,
                                  r_node.span.col,
                                  "Invalid rating '\{raw_rating}' in ev-compare: expected 低, 中, 高, low, mid, high, or ?",
                                )
                            }
                          _ =>
                            push_plane1(
                              diags,
                              "E_COMPARE_INVALID_RATING",
                              r_node.span.line,
                              r_node.span.col,
                              "Rating value in ev-compare must be a scalar token",
                            )
                        }
                      }
                      criteria.push({ name: crit_name, ratings, })
                    }
                    _ =>
                      push_plane1(
                        diags,
                        "E_COMPARE_INVALID_RATING",
                        c_kv.value_span.line,
                        c_kv.value_span.col,
                        "Criterion '\{crit_name}' must map to a rating list",
                      )
                  }
                }
                _ =>
                  push_plane1(
                    diags,
                    "E_COMPARE_INVALID_CRITERION",
                    c_node.span.line,
                    c_node.span.col,
                    "Each entry in ev-compare 'criteria' must be a single-key mapping",
                  )
              }
            }
          }
        @yaml.YamlValue::Scalar(s) if trim_ws(s).is_empty() =>
          push_plane1(
            diags,
            "E_COMPARE_EMPTY_CRITERIA",
            kv.value_span.line,
            kv.value_span.col,
            "ev-compare 'criteria' must contain at least one criterion",
          )
        _ =>
          push_plane1(
            diags,
            "E_COMPARE_INVALID_CRITERION",
            kv.value_span.line,
            kv.value_span.col,
            "ev-compare 'criteria' must be a list of criterion mappings",
          )
      }
  }

  // 3. Validate `verdict`.
  let mut verdict_str = ""
  let mut verdict_index : Int32 = -1
  match verdict_kv {
    None =>
      push_plane1(
        diags,
        "E_COMPARE_MISSING_KEY",
        root.span.line,
        root.span.col,
        "Missing required key 'verdict' in ev-compare block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Scalar(v) =>
          if options_is_mapping {
            let mut found : Int32 = -1
            for idx, key in option_keys {
              if key == v {
                found = idx
                break
              }
            }
            if found >= 0 {
              verdict_str = v
              verdict_index = found
            } else {
              push_plane1(
                diags,
                "E_COMPARE_UNKNOWN_VERDICT",
                kv.value_span.line,
                kv.value_span.col,
                "Unknown verdict '\{v}': must match a key declared in 'options'",
              )
            }
          } else if trim_ws(v).is_empty() {
            push_plane1(
              diags,
              "E_COMPARE_UNKNOWN_VERDICT",
              kv.value_span.line,
              kv.value_span.col,
              "Verdict in ev-compare must be a non-empty option key",
            )
          }
        _ =>
          push_plane1(
            diags,
            "E_COMPARE_UNKNOWN_VERDICT",
            kv.value_span.line,
            kv.value_span.col,
            "Verdict in ev-compare must be a scalar option key",
          )
      }
  }

  if diags.length() > before_errs ||
    verdict_index < 0 ||
    verdict_index >= options.length() {
    return None
  }
  Some({
    options,
    criteria,
    verdict: verdict_str,
    verdict_index,
    span: fence_span,
  })
}
