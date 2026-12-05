///|
const MAX_FLOW_LANES : Int32 = 8

///|
const MAX_FLOW_STEPS : Int32 = 32

///|
const MAX_FLOW_EDGES : Int32 = 64

///|
fn validate_flow(
  body : String,
  content_span : @ir.Span,
  fence_span : @ir.Span,
  diags : Array[@ir.Diagnostic],
) -> @ir.FlowBlock? {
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
        "E_FLOW_NOT_MAPPING",
        root.span.line,
        root.span.col,
        "ev-flow block must be a top-level YAML mapping",
      )
      return None
    }
  }

  let before_errs = diags.length()
  let mut title_kv : @yaml.YamlKeyValue? = None
  let mut lanes_kv : @yaml.YamlKeyValue? = None
  let mut steps_kv : @yaml.YamlKeyValue? = None
  let mut edges_kv : @yaml.YamlKeyValue? = None

  for kv in kvs {
    match kv.key {
      "title" => title_kv = Some(kv)
      "lanes" => lanes_kv = Some(kv)
      "steps" => steps_kv = Some(kv)
      "edges" => edges_kv = Some(kv)
      _ =>
        push_plane1(
          diags,
          "E_FLOW_UNKNOWN_KEY",
          kv.key_span.line,
          kv.key_span.col,
          "Unknown key '\{kv.key}' in ev-flow block (allowed: title, lanes, steps, edges)",
        )
    }
  }

  // 1. Validate `title` (required non-empty trimmed scalar).
  let mut title_str = ""
  match title_kv {
    None =>
      push_plane1(
        diags,
        "E_FLOW_MISSING_TITLE",
        root.span.line,
        root.span.col,
        "Missing required key 'title' in ev-flow block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Scalar(raw) => {
          let trimmed = trim_ws(raw)
          if trimmed.is_empty() {
            push_plane1(
              diags,
              "E_FLOW_INVALID_TITLE",
              kv.value_span.line,
              kv.value_span.col,
              "ev-flow 'title' must be a non-empty string",
            )
          } else {
            title_str = trimmed
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_FLOW_INVALID_TITLE",
            kv.value_span.line,
            kv.value_span.col,
            "ev-flow 'title' must be a scalar string",
          )
      }
  }

  // 2. Validate `lanes` (optional sequence of 0..=8 mappings).
  let lanes : Array[@ir.FlowLane] = []
  let declared_lanes : Map[String, Bool] = Map([])
  match lanes_kv {
    None => ()
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(lane_nodes) => {
          if lane_nodes.length() > MAX_FLOW_LANES {
            push_plane1(
              diags,
              "E_FLOW_TOO_LARGE",
              kv.value_span.line,
              kv.value_span.col,
              "ev-flow 'lanes' exceeds maximum of \{MAX_FLOW_LANES} lanes (got \{lane_nodes.length()})",
            )
          }
          for lane_node in lane_nodes {
            match lane_node.value {
              @yaml.YamlValue::Mapping(l_kvs) => {
                let item_before = diags.length()
                let mut has_id = false
                let mut id_str = ""
                let mut has_label = false
                let mut label_str = ""
                for lkv in l_kvs {
                  match lkv.key {
                    "id" => {
                      has_id = true
                      match lkv.value {
                        @yaml.YamlValue::Scalar(raw) => {
                          let trimmed = trim_ws(raw)
                          if trimmed.is_empty() {
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_LANES",
                              lkv.value_span.line,
                              lkv.value_span.col,
                              "ev-flow lane 'id' must be a non-empty string",
                            )
                          } else if declared_lanes.contains(trimmed) {
                            push_plane1(
                              diags,
                              "E_FLOW_DUPLICATE_LANE",
                              lkv.value_span.line,
                              lkv.value_span.col,
                              "Duplicate lane id '\{trimmed}' in ev-flow block",
                            )
                          } else {
                            declared_lanes[trimmed] = true
                            id_str = trimmed
                          }
                        }
                        _ =>
                          push_plane1(
                            diags,
                            "E_FLOW_INVALID_LANES",
                            lkv.value_span.line,
                            lkv.value_span.col,
                            "ev-flow lane 'id' must be a scalar string",
                          )
                      }
                    }
                    "label" => {
                      has_label = true
                      match lkv.value {
                        @yaml.YamlValue::Scalar(raw) => {
                          let trimmed = trim_ws(raw)
                          if trimmed.is_empty() {
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_LANES",
                              lkv.value_span.line,
                              lkv.value_span.col,
                              "ev-flow lane 'label' must be a non-empty string",
                            )
                          } else {
                            label_str = trimmed
                          }
                        }
                        _ =>
                          push_plane1(
                            diags,
                            "E_FLOW_INVALID_LANES",
                            lkv.value_span.line,
                            lkv.value_span.col,
                            "ev-flow lane 'label' must be a scalar string",
                          )
                      }
                    }
                    _ =>
                      push_plane1(
                        diags,
                        "E_FLOW_UNKNOWN_KEY",
                        lkv.key_span.line,
                        lkv.key_span.col,
                        "Unknown key '\{lkv.key}' in ev-flow lane (allowed: id, label)",
                      )
                  }
                }
                if !has_id {
                  push_plane1(
                    diags,
                    "E_FLOW_INVALID_LANES",
                    lane_node.span.line,
                    lane_node.span.col,
                    "Missing required key 'id' in ev-flow lane",
                  )
                }
                if !has_label {
                  push_plane1(
                    diags,
                    "E_FLOW_INVALID_LANES",
                    lane_node.span.line,
                    lane_node.span.col,
                    "Missing required key 'label' in ev-flow lane",
                  )
                }
                if diags.length() == item_before {
                  lanes.push({ id: id_str, label: label_str, })
                }
              }
              _ =>
                push_plane1(
                  diags,
                  "E_FLOW_INVALID_LANES",
                  lane_node.span.line,
                  lane_node.span.col,
                  "Each entry in ev-flow 'lanes' must be a mapping with 'id' and 'label'",
                )
            }
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_FLOW_INVALID_LANES",
            kv.value_span.line,
            kv.value_span.col,
            "ev-flow 'lanes' must be a sequence of lane mappings",
          )
      }
  }

  // 3. Validate `steps` (required sequence of 1..=32 mappings).
  let steps : Array[@ir.FlowStep] = []
  let declared_steps : Map[String, Bool] = Map([])
  match steps_kv {
    None =>
      push_plane1(
        diags,
        "E_FLOW_MISSING_STEPS",
        root.span.line,
        root.span.col,
        "Missing required key 'steps' in ev-flow block",
      )
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(step_nodes) =>
          if step_nodes.is_empty() {
            push_plane1(
              diags,
              "E_FLOW_INVALID_STEPS",
              kv.value_span.line,
              kv.value_span.col,
              "ev-flow 'steps' must contain at least 1 step",
            )
          } else {
            if step_nodes.length() > MAX_FLOW_STEPS {
              push_plane1(
                diags,
                "E_FLOW_TOO_LARGE",
                kv.value_span.line,
                kv.value_span.col,
                "ev-flow 'steps' exceeds maximum of \{MAX_FLOW_STEPS} steps (got \{step_nodes.length()})",
              )
            }
            for step_node in step_nodes {
              match step_node.value {
                @yaml.YamlValue::Mapping(s_kvs) => {
                  let item_before = diags.length()
                  let mut has_id = false
                  let mut id_str = ""
                  let mut has_label = false
                  let mut label_str = ""
                  let mut lane_opt : String? = None
                  let mut note_opt : String? = None
                  let mut kind : @ir.FlowStepKind = @ir.FlowStepKind::Step
                  let mut zone : @ir.FlowZone = @ir.FlowZone::Neutral
                  for skv in s_kvs {
                    match skv.key {
                      "id" => {
                        has_id = true
                        match skv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            if trimmed.is_empty() {
                              push_plane1(
                                diags,
                                "E_FLOW_INVALID_STEPS",
                                skv.value_span.line,
                                skv.value_span.col,
                                "ev-flow step 'id' must be a non-empty string",
                              )
                            } else if declared_steps.contains(trimmed) {
                              push_plane1(
                                diags,
                                "E_FLOW_DUPLICATE_STEP",
                                skv.value_span.line,
                                skv.value_span.col,
                                "Duplicate step id '\{trimmed}' in ev-flow block",
                              )
                            } else {
                              declared_steps[trimmed] = true
                              id_str = trimmed
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_STEPS",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'id' must be a scalar string",
                            )
                        }
                      }
                      "label" => {
                        has_label = true
                        match skv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            if trimmed.is_empty() {
                              push_plane1(
                                diags,
                                "E_FLOW_INVALID_STEPS",
                                skv.value_span.line,
                                skv.value_span.col,
                                "ev-flow step 'label' must be a non-empty string",
                              )
                            } else {
                              label_str = trimmed
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_STEPS",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'label' must be a scalar string",
                            )
                        }
                      }
                      "lane" =>
                        match skv.value {
                          @yaml.YamlValue::Scalar(raw) => {
                            let trimmed = trim_ws(raw)
                            if trimmed.is_empty() {
                              push_plane1(
                                diags,
                                "E_FLOW_INVALID_STEPS",
                                skv.value_span.line,
                                skv.value_span.col,
                                "ev-flow step 'lane' must be a non-empty lane id",
                              )
                            } else if !declared_lanes.contains(trimmed) {
                              push_plane1(
                                diags,
                                "E_FLOW_UNKNOWN_LANE",
                                skv.value_span.line,
                                skv.value_span.col,
                                "Unknown lane '\{trimmed}' in ev-flow step: must match a declared lane id",
                              )
                            } else {
                              lane_opt = Some(trimmed)
                            }
                          }
                          _ =>
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_STEPS",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'lane' must be a scalar lane id",
                            )
                        }
                      "note" =>
                        match skv.value {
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
                              "E_FLOW_INVALID_STEPS",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'note' must be a scalar string",
                            )
                        }
                      "kind" =>
                        match skv.value {
                          @yaml.YamlValue::Scalar(raw) =>
                            match @ir.FlowStepKind::parse(raw) {
                              Some(parsed_kind) => kind = parsed_kind
                              None =>
                                push_plane1(
                                  diags,
                                  "E_FLOW_INVALID_KIND",
                                  skv.value_span.line,
                                  skv.value_span.col,
                                  "Invalid ev-flow step kind '\{raw}': expected step, gate, start, or end",
                                )
                            }
                          _ =>
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_KIND",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'kind' must be a scalar token",
                            )
                        }
                      "zone" =>
                        match skv.value {
                          @yaml.YamlValue::Scalar(raw) =>
                            match @ir.FlowZone::parse(raw) {
                              Some(parsed_zone) => zone = parsed_zone
                              None =>
                                push_plane1(
                                  diags,
                                  "E_FLOW_INVALID_ZONE",
                                  skv.value_span.line,
                                  skv.value_span.col,
                                  "Invalid ev-flow step zone '\{raw}': expected reversible, gate, irreversible, or neutral",
                                )
                            }
                          _ =>
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_ZONE",
                              skv.value_span.line,
                              skv.value_span.col,
                              "ev-flow step 'zone' must be a scalar token",
                            )
                        }
                      _ =>
                        push_plane1(
                          diags,
                          "E_FLOW_UNKNOWN_KEY",
                          skv.key_span.line,
                          skv.key_span.col,
                          "Unknown key '\{skv.key}' in ev-flow step (allowed: id, label, lane, note, kind, zone)",
                        )
                    }
                  }
                  if !has_id {
                    push_plane1(
                      diags,
                      "E_FLOW_INVALID_STEPS",
                      step_node.span.line,
                      step_node.span.col,
                      "Missing required key 'id' in ev-flow step",
                    )
                  }
                  if !has_label {
                    push_plane1(
                      diags,
                      "E_FLOW_INVALID_STEPS",
                      step_node.span.line,
                      step_node.span.col,
                      "Missing required key 'label' in ev-flow step",
                    )
                  }
                  if diags.length() == item_before {
                    steps.push({
                      id: id_str,
                      label: label_str,
                      lane: lane_opt,
                      note: note_opt,
                      kind,
                      zone,
                    })
                  }
                }
                _ =>
                  push_plane1(
                    diags,
                    "E_FLOW_INVALID_STEPS",
                    step_node.span.line,
                    step_node.span.col,
                    "Each entry in ev-flow 'steps' must be a mapping with 'id' and 'label'",
                  )
              }
            }
          }
        _ =>
          push_plane1(
            diags,
            "E_FLOW_INVALID_STEPS",
            kv.value_span.line,
            kv.value_span.col,
            "ev-flow 'steps' must be a sequence of step mappings",
          )
      }
  }

  // 4. Validate `edges` (optional sequence of 0..=64 mappings; omit for sequential chain).
  let edges : Array[@ir.FlowEdge] = []
  match edges_kv {
    None =>
      if diags.length() == before_errs && steps.length() >= 2 {
        for i = 0; i + 1 < steps.length(); i = i + 1 {
          edges.push({ from: steps[i].id, to: steps[i + 1].id, label: None, })
        }
      }
    Some(kv) =>
      match kv.value {
        @yaml.YamlValue::Sequence(edge_nodes) => {
          if edge_nodes.length() > MAX_FLOW_EDGES {
            push_plane1(
              diags,
              "E_FLOW_TOO_LARGE",
              kv.value_span.line,
              kv.value_span.col,
              "ev-flow 'edges' exceeds maximum of \{MAX_FLOW_EDGES} edges (got \{edge_nodes.length()})",
            )
          }
          for edge_node in edge_nodes {
            match edge_node.value {
              @yaml.YamlValue::Mapping(e_kvs) => {
                let item_before = diags.length()
                let mut has_from = false
                let mut from_str = ""
                let mut has_to = false
                let mut to_str = ""
                let mut label_opt : String? = None
                for ekv in e_kvs {
                  match ekv.key {
                    "from" => {
                      has_from = true
                      match ekv.value {
                        @yaml.YamlValue::Scalar(raw) => {
                          let trimmed = trim_ws(raw)
                          if trimmed.is_empty() {
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_EDGES",
                              ekv.value_span.line,
                              ekv.value_span.col,
                              "ev-flow edge 'from' must be a non-empty step id",
                            )
                          } else if !declared_steps.contains(trimmed) {
                            push_plane1(
                              diags,
                              "E_FLOW_UNKNOWN_STEP",
                              ekv.value_span.line,
                              ekv.value_span.col,
                              "Unknown step '\{trimmed}' in ev-flow edge 'from': must match a declared step id",
                            )
                          } else {
                            from_str = trimmed
                          }
                        }
                        _ =>
                          push_plane1(
                            diags,
                            "E_FLOW_INVALID_EDGES",
                            ekv.value_span.line,
                            ekv.value_span.col,
                            "ev-flow edge 'from' must be a scalar step id",
                          )
                      }
                    }
                    "to" => {
                      has_to = true
                      match ekv.value {
                        @yaml.YamlValue::Scalar(raw) => {
                          let trimmed = trim_ws(raw)
                          if trimmed.is_empty() {
                            push_plane1(
                              diags,
                              "E_FLOW_INVALID_EDGES",
                              ekv.value_span.line,
                              ekv.value_span.col,
                              "ev-flow edge 'to' must be a non-empty step id",
                            )
                          } else if !declared_steps.contains(trimmed) {
                            push_plane1(
                              diags,
                              "E_FLOW_UNKNOWN_STEP",
                              ekv.value_span.line,
                              ekv.value_span.col,
                              "Unknown step '\{trimmed}' in ev-flow edge 'to': must match a declared step id",
                            )
                          } else {
                            to_str = trimmed
                          }
                        }
                        _ =>
                          push_plane1(
                            diags,
                            "E_FLOW_INVALID_EDGES",
                            ekv.value_span.line,
                            ekv.value_span.col,
                            "ev-flow edge 'to' must be a scalar step id",
                          )
                      }
                    }
                    "label" =>
                      match ekv.value {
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
                            "E_FLOW_INVALID_EDGES",
                            ekv.value_span.line,
                            ekv.value_span.col,
                            "ev-flow edge 'label' must be a scalar string",
                          )
                      }
                    _ =>
                      push_plane1(
                        diags,
                        "E_FLOW_UNKNOWN_KEY",
                        ekv.key_span.line,
                        ekv.key_span.col,
                        "Unknown key '\{ekv.key}' in ev-flow edge (allowed: from, to, label)",
                      )
                  }
                }
                if !has_from {
                  push_plane1(
                    diags,
                    "E_FLOW_INVALID_EDGES",
                    edge_node.span.line,
                    edge_node.span.col,
                    "Missing required key 'from' in ev-flow edge",
                  )
                }
                if !has_to {
                  push_plane1(
                    diags,
                    "E_FLOW_INVALID_EDGES",
                    edge_node.span.line,
                    edge_node.span.col,
                    "Missing required key 'to' in ev-flow edge",
                  )
                }
                if diags.length() == item_before {
                  edges.push({ from: from_str, to: to_str, label: label_opt, })
                }
              }
              _ =>
                push_plane1(
                  diags,
                  "E_FLOW_INVALID_EDGES",
                  edge_node.span.line,
                  edge_node.span.col,
                  "Each entry in ev-flow 'edges' must be a mapping with 'from' and 'to'",
                )
            }
          }
        }
        _ =>
          push_plane1(
            diags,
            "E_FLOW_INVALID_EDGES",
            kv.value_span.line,
            kv.value_span.col,
            "ev-flow 'edges' must be a sequence of edge mappings",
          )
      }
  }

  if diags.length() > before_errs {
    return None
  }
  Some({ title: title_str, lanes, steps, edges, span: fence_span, })
}
