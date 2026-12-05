///|
/// Decodes one Unicode scalar value starting at UTF-16 code-unit index `idx`.
fn next_unicode_scalar(s : String, idx : Int32) -> (Int32, Int32) {
  let cu = s.code_unit_at(idx).to_int()
  if cu >= 0xd800 && cu <= 0xdbff && idx + 1 < s.length() {
    let lo = s.code_unit_at(idx + 1).to_int()
    if lo >= 0xdc00 && lo <= 0xdfff {
      let cp = 0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00)
      return (cp, idx + 2)
    }
  }
  (cu, idx + 1)
}

///|
/// Lexicographical comparison over Unicode scalar values (never shortlex).
fn compare_str_lex(a : String, b : String) -> Int32 {
  let mut ia : Int32 = 0
  let mut ib : Int32 = 0
  let la = a.length()
  let lb = b.length()
  while ia < la && ib < lb {
    let (ca, next_a) = next_unicode_scalar(a, ia)
    let (cb, next_b) = next_unicode_scalar(b, ib)
    if ca < cb {
      return -1
    }
    if ca > cb {
      return 1
    }
    ia = next_a
    ib = next_b
  }
  if ia < la {
    1
  } else if ib < lb {
    -1
  } else {
    0
  }
}

///|
fn dep_role_priority(role : String) -> Int32 {
  match role {
    "supersedes" => 3
    "depends-on" => 2
    _ => 1
  }
}

///|
fn upsert_dep_ref(
  role_by_id : Map[String, String],
  id : String,
  role : String,
) -> Unit {
  if id.is_empty() {
    return
  }
  let prio = dep_role_priority(role)
  match role_by_id.get(id) {
    Some(existing_role) =>
      if prio > dep_role_priority(existing_role) {
        role_by_id[id] = role
      }
    None => role_by_id[id] = role
  }
}

///|
/// Collects unique related ADR references with priority
/// `supersedes` > `depends-on` > `ref`, sorted in Unicode scalar
/// lexicographical order.
fn collect_dep_nodes(doc : @ir.DocumentIR) -> Array[@layout.DepNodeInput] {
  let role_by_id : Map[String, String] = Map([])
  for id in doc.frontmatter.supersedes {
    upsert_dep_ref(role_by_id, id, "supersedes")
  }
  for id in doc.frontmatter.depends_on {
    upsert_dep_ref(role_by_id, id, "depends-on")
  }
  for id in doc.adr_refs {
    upsert_dep_ref(role_by_id, id, "ref")
  }
  let refs : Array[@layout.DepNodeInput] = []
  for id, role in role_by_id {
    refs.push({ id, role, })
  }
  refs.sort_by(fn(a, b) { compare_str_lex(a.id, b.id) })
  refs
}

///|
fn dep_role_css_class(role : String) -> String {
  match role {
    "supersedes" => "ev-dep-supersedes"
    "depends-on" => "ev-dep-depends"
    _ => "ev-dep-ref"
  }
}

///|
fn dep_role_label(role : String) -> String {
  match role {
    "supersedes" => "supersedes"
    "depends-on" => "depends-on"
    _ => "references"
  }
}

///|
fn render_dep_fallback_group(
  buf : StringBuilder,
  heading : String,
  role_cls : String,
  ids : Array[String],
) -> Unit {
  if ids.is_empty() {
    return
  }
  buf.write_string("<div class=\"ev-dep-fallback-group ")
  buf.write_string(role_cls)
  buf.write_string("\"><h4 class=\"ev-dep-fallback-heading\">")
  write_escaped_text(buf, heading)
  buf.write_string(" (")
  buf.write_string(ids.length().to_string())
  buf.write_string(")</h4><ul class=\"ev-dep-fallback-list\">")
  for id in ids {
    buf.write_string("<li><span class=\"ev-adr-ref\">[[")
    write_escaped_text(buf, id)
    buf.write_string("]]</span></li>")
  }
  buf.write_string("</ul></div>")
}

///|
/// Renders the auto-generated ADR dependency graph as a compact inline SVG
/// (1..24 unique refs) or an accessible grouped HTML+CSS ledger (> 24 refs).
fn render_dep_graph(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  refs : Array[@layout.DepNodeInput],
  state : RenderState,
) -> Unit {
  if refs.is_empty() {
    return
  }
  let mut sup_count : Int32 = 0
  let mut dep_count : Int32 = 0
  let mut ref_count : Int32 = 0
  for r in refs {
    match r.role {
      "supersedes" => sup_count += 1
      "depends-on" => dep_count += 1
      _ => ref_count += 1
    }
  }

  if !@layout.is_compact_dep_graph(refs) {
    let sup_ids : Array[String] = []
    let dep_ids : Array[String] = []
    let ref_ids : Array[String] = []
    for r in refs {
      match r.role {
        "supersedes" => sup_ids.push(r.id)
        "depends-on" => dep_ids.push(r.id)
        _ => ref_ids.push(r.id)
      }
    }
    buf.write_string(
      "<figure class=\"ev-dep-figure ev-dep-figure-fallback\"><figcaption class=\"ev-dep-caption\">Related ADR Dependency Ledger (",
    )
    buf.write_string(refs.length().to_string())
    buf.write_string(" references)</figcaption><div class=\"ev-dep-fallback\">")
    render_dep_fallback_group(buf, "Supersedes", "ev-dep-supersedes", sup_ids)
    render_dep_fallback_group(buf, "Depends on", "ev-dep-depends", dep_ids)
    render_dep_fallback_group(buf, "Referenced in body", "ev-dep-ref", ref_ids)
    buf.write_string("</div></figure>")
    return
  }

  let status_text = doc.frontmatter.status.as_str()
  let laid = @layout.layout_dep_graph(refs, "Current ADR", status_text)
  let mut cur_x : Int32 = 0
  for node in laid.nodes {
    if node.is_current {
      cur_x = node.x
      break
    }
  }

  let svg_id = state.alloc_svg_id()
  let id_str = svg_id.to_string()
  let title_id = "ev-dep-title-" + id_str
  let desc_id = "ev-dep-desc-" + id_str

  buf.write_string(
    "<figure class=\"ev-dep-figure\"><figcaption class=\"ev-dep-caption\">Related ADR Dependency Graph (",
  )
  buf.write_string(refs.length().to_string())
  if refs.length() == 1 {
    buf.write_string(" reference)</figcaption>")
  } else {
    buf.write_string(" references)</figcaption>")
  }
  buf.write_string("<div class=\"ev-svg-scroll\">")
  write_svg_open(buf, "ev-dep-svg", title_id, desc_id, laid.width, laid.height)

  buf.write_string("<title id=\"")
  buf.write_string(title_id)
  buf.write_string("\">Related ADR Dependency Graph</title>")
  buf.write_string("<desc id=\"")
  buf.write_string(desc_id)
  buf.write_string("\">Directed graph with ")
  buf.write_string(refs.length().to_string())
  buf.write_string(" related ADR references (")
  buf.write_string(sup_count.to_string())
  buf.write_string(" supersedes, ")
  buf.write_string(dep_count.to_string())
  buf.write_string(" depends-on, ")
  buf.write_string(ref_count.to_string())
  buf.write_string(" body references) pointing to the current ADR.</desc>")

  buf.write_string("<g class=\"ev-dep-edges\">")
  for edge in laid.edges {
    let role_cls = dep_role_css_class(edge.role)
    let line_cls = "ev-dep-edge " + role_cls
    for seg in edge.segments {
      write_svg_line(buf, line_cls, seg.x1, seg.y1, seg.x2, seg.y2)
    }
    let dir = if edge.arrow_tip_x <= cur_x { "right" } else { "left" }
    write_svg_arrow_polygon(
      buf,
      "ev-dep-arrow " + role_cls,
      edge.arrow_tip_x,
      edge.arrow_tip_y,
      dir,
    )
  }
  buf.write_string("</g>")

  buf.write_string("<g class=\"ev-dep-nodes\">")
  for node in laid.nodes {
    let cx = node.x + node.width / 2
    if node.is_current {
      buf.write_string("<g class=\"ev-dep-node ev-dep-current\">")
      write_svg_rect(
        buf,
        "ev-dep-box ev-dep-box-current",
        node.x,
        node.y,
        node.width,
        node.height,
        6,
        6,
      )
      let cy = node.y + node.height / 2
      write_svg_text(buf, "ev-dep-current-label", cx, cy - 3, node.label)
      write_svg_text(buf, "ev-dep-current-status", cx, cy + 15, node.role)
      buf.write_string("</g>")
    } else {
      let role_cls = dep_role_css_class(node.role)
      buf.write_string("<g class=\"ev-dep-node ")
      buf.write_string(role_cls)
      buf.write_string("\">")
      write_svg_rect(
        buf,
        "ev-dep-box " + role_cls,
        node.x,
        node.y,
        node.width,
        node.height,
        4,
        4,
      )
      write_svg_text(buf, "ev-dep-label", cx, node.y + 20, node.label)
      write_svg_text(
        buf,
        "ev-dep-role",
        cx,
        node.y + 36,
        dep_role_label(node.role),
      )
      buf.write_string("</g>")
    }
  }
  buf.write_string("</g></svg></div>")
  buf.write_string("<div class=\"ev-dep-legend\" aria-label=\"Edge roles\">")
  if sup_count > 0 {
    buf.write_string(
      "<span class=\"ev-dep-legend-item\"><span class=\"ev-dep-swatch ev-dep-supersedes\" aria-hidden=\"true\"></span>supersedes (",
    )
    buf.write_string(sup_count.to_string())
    buf.write_string(")</span>")
  }
  if dep_count > 0 {
    buf.write_string(
      "<span class=\"ev-dep-legend-item\"><span class=\"ev-dep-swatch ev-dep-depends\" aria-hidden=\"true\"></span>depends-on (",
    )
    buf.write_string(dep_count.to_string())
    buf.write_string(")</span>")
  }
  if ref_count > 0 {
    buf.write_string(
      "<span class=\"ev-dep-legend-item\"><span class=\"ev-dep-swatch ev-dep-ref\" aria-hidden=\"true\"></span>references (",
    )
    buf.write_string(ref_count.to_string())
    buf.write_string(")</span>")
  }
  buf.write_string("</div></figure>")
}

///|
fn flow_block_to_layout(flow : @ir.FlowBlock) -> @layout.FlowLayoutInput {
  let lanes : Array[@layout.FlowLaneInput] = []
  for lane in flow.lanes {
    lanes.push({ id: lane.id, label: lane.label, })
  }
  let steps : Array[@layout.FlowStepInput] = []
  for step in flow.steps {
    steps.push({
      id: step.id,
      label: step.label,
      lane: step.lane,
      note: step.note,
      kind: step.kind.as_str(),
      zone: step.zone.as_str(),
    })
  }
  let edges : Array[@layout.FlowEdgeInput] = []
  for edge in flow.edges {
    edges.push({ from: edge.from, to: edge.to, label: edge.label, })
  }
  { title: flow.title, lanes, steps, edges, }
}

///|
fn flow_zone_band_class(zone : String) -> String {
  match zone {
    "reversible" => "ev-flow-zone ev-flow-zone-reversible"
    "gate" => "ev-flow-zone ev-flow-zone-gate"
    "irreversible" => "ev-flow-zone ev-flow-zone-irreversible"
    _ => "ev-flow-zone"
  }
}

///|
fn flow_zone_label_class(zone : String) -> String {
  match zone {
    "reversible" => "ev-flow-zone-label ev-flow-zone-label-reversible"
    "gate" => "ev-flow-zone-label ev-flow-zone-label-gate"
    "irreversible" => "ev-flow-zone-label ev-flow-zone-label-irreversible"
    _ => "ev-flow-zone-label"
  }
}

///|
fn flow_zone_display(zone : String) -> String {
  match zone {
    "reversible" => "Reversible"
    "gate" => "Gate"
    "irreversible" => "Irreversible"
    _ => "Neutral"
  }
}

///|
fn flow_box_class(kind : String, zone : String) -> String {
  let kind_cls = match kind {
    "gate" => " ev-flow-box-gate"
    "start" => " ev-flow-box-start"
    "end" => " ev-flow-box-end"
    _ => ""
  }
  let zone_cls = match zone {
    "reversible" => " ev-flow-box-reversible"
    "gate" => " ev-flow-box-zone-gate"
    "irreversible" => " ev-flow-box-irreversible"
    _ => ""
  }
  "ev-flow-box" + kind_cls + zone_cls
}

///|
fn flow_node_group_class(kind : String, zone : String) -> String {
  let kind_cls = match kind {
    "gate" => " ev-flow-node-gate"
    "start" => " ev-flow-node-start"
    "end" => " ev-flow-node-end"
    _ => ""
  }
  let zone_cls = match zone {
    "reversible" => " ev-flow-node-reversible"
    "gate" => " ev-flow-node-zone-gate"
    "irreversible" => " ev-flow-node-irreversible"
    _ => ""
  }
  "ev-flow-node" + kind_cls + zone_cls
}

///|
fn lookup_lane_label(lanes : Array[@ir.FlowLane], lane_id : String) -> String {
  for lane in lanes {
    if lane.id == lane_id {
      return lane.label
    }
  }
  lane_id
}

///|
fn lookup_step_label(steps : Array[@ir.FlowStep], step_id : String) -> String {
  for step in steps {
    if step.id == step_id {
      return step.label
    }
  }
  step_id
}

///|
fn render_flow_fallback(buf : StringBuilder, flow : @ir.FlowBlock) -> Unit {
  buf.write_string(
    "<figure class=\"ev-flow-figure ev-flow-figure-fallback\"><figcaption class=\"ev-flow-caption\">",
  )
  write_escaped_text(buf, flow.title)
  buf.write_string("</figcaption><ol class=\"ev-flow-fallback\">")
  for step in flow.steps {
    let zone_str = step.zone.as_str()
    let item_cls = match zone_str {
      "reversible" => "ev-flow-fallback-item ev-flow-zone-reversible"
      "gate" => "ev-flow-fallback-item ev-flow-zone-gate"
      "irreversible" => "ev-flow-fallback-item ev-flow-zone-irreversible"
      _ => "ev-flow-fallback-item"
    }
    buf.write_string("<li class=\"")
    buf.write_string(item_cls)
    buf.write_string(
      "\"><div class=\"ev-flow-fallback-head\"><strong class=\"ev-flow-fallback-label\">",
    )
    write_escaped_text(buf, step.label)
    buf.write_string("</strong>")
    let has_meta = step.kind != @ir.FlowStepKind::Step ||
      step.zone != @ir.FlowZone::Neutral ||
      !(step.lane is None)
    if has_meta {
      buf.write_string("<span class=\"ev-flow-fallback-meta\">")
      let mut need_sep = false
      match step.lane {
        Some(lid) => {
          write_escaped_text(buf, lookup_lane_label(flow.lanes, lid))
          need_sep = true
        }
        None => ()
      }
      if step.kind != @ir.FlowStepKind::Step {
        if need_sep {
          buf.write_string(" · ")
        }
        write_escaped_text(buf, step.kind.as_str())
        need_sep = true
      }
      if step.zone != @ir.FlowZone::Neutral {
        if need_sep {
          buf.write_string(" · ")
        }
        write_escaped_text(buf, flow_zone_display(zone_str))
      }
      buf.write_string("</span>")
    }
    buf.write_string("</div>")
    match step.note {
      Some(note_text) =>
        if !note_text.is_empty() {
          buf.write_string("<p class=\"ev-flow-fallback-note\">")
          write_escaped_text(buf, note_text)
          buf.write_string("</p>")
        }
      None => ()
    }
    let outgoing : Array[@ir.FlowEdge] = []
    for edge in flow.edges {
      if edge.from == step.id {
        outgoing.push(edge)
      }
    }
    if !outgoing.is_empty() {
      buf.write_string("<div class=\"ev-flow-fallback-edges\">Next: ")
      for i, edge in outgoing {
        if i > 0 {
          buf.write_string(", ")
        }
        write_escaped_text(buf, lookup_step_label(flow.steps, edge.to))
        match edge.label {
          Some(lbl) =>
            if !lbl.is_empty() {
              buf.write_string(" (")
              write_escaped_text(buf, lbl)
              buf.write_char(')')
            }
          None => ()
        }
      }
      buf.write_string("</div>")
    }
    buf.write_string("</li>")
  }
  buf.write_string("</ol></figure>")
}

///|
/// Renders an `ev-flow` block as a deterministic pure-integer swimlane/zone
/// inline SVG when within compact limits, or as a structured HTML ordered stage
/// list when limits are exceeded.
fn render_flow_block(
  buf : StringBuilder,
  flow : @ir.FlowBlock,
  state : RenderState,
) -> Unit {
  let input = flow_block_to_layout(flow)
  if !@layout.is_compact_flow(input) {
    render_flow_fallback(buf, flow)
    return
  }
  let laid = @layout.layout_compact_flow(input)
  let svg_id = state.alloc_svg_id()
  let id_str = svg_id.to_string()
  let title_id = "ev-flow-title-" + id_str
  let desc_id = "ev-flow-desc-" + id_str

  buf.write_string(
    "<figure class=\"ev-flow-figure\"><figcaption class=\"ev-flow-caption\">",
  )
  write_escaped_text(buf, flow.title)
  buf.write_string("</figcaption><div class=\"ev-svg-scroll\">")
  write_svg_open(buf, "ev-flow-svg", title_id, desc_id, laid.width, laid.height)

  buf.write_string("<title id=\"")
  buf.write_string(title_id)
  buf.write_string("\">")
  write_escaped_text(buf, flow.title)
  buf.write_string("</title>")

  buf.write_string("<desc id=\"")
  buf.write_string(desc_id)
  buf.write_string("\">Flow diagram with ")
  buf.write_string(flow.steps.length().to_string())
  buf.write_string(" steps, ")
  buf.write_string(flow.lanes.length().to_string())
  buf.write_string(" lanes, and ")
  buf.write_string(flow.edges.length().to_string())
  buf.write_string(" transitions for ")
  write_escaped_text(buf, flow.title)
  buf.write_string(".</desc>")

  if !laid.lanes.is_empty() {
    buf.write_string("<g class=\"ev-flow-lanes\">")
    for idx, lane in laid.lanes {
      let lane_cls = if idx % 2 == 1 {
        "ev-flow-lane-bg ev-flow-lane-bg-alt"
      } else {
        "ev-flow-lane-bg"
      }
      write_svg_rect(
        buf,
        lane_cls,
        lane.x,
        lane.y,
        lane.width,
        lane.height,
        4,
        4,
      )
    }
    buf.write_string("</g>")
  }

  if !laid.zones.is_empty() {
    buf.write_string("<g class=\"ev-flow-zones\">")
    for z in laid.zones {
      write_svg_rect(
        buf,
        flow_zone_band_class(z.zone),
        z.x,
        z.y,
        z.width,
        z.height,
        4,
        4,
      )
      write_svg_text(
        buf,
        flow_zone_label_class(z.zone),
        z.x + 10,
        z.y + 21,
        flow_zone_display(z.zone),
      )
    }
    buf.write_string("</g>")
  }

  if !laid.lanes.is_empty() {
    buf.write_string("<g class=\"ev-flow-lane-labels\">")
    for lane in laid.lanes {
      write_svg_text(
        buf,
        "ev-flow-lane-label",
        lane.x + 14,
        lane.y + lane.height / 2 + 4,
        lane.label,
      )
    }
    buf.write_string("</g>")
  }

  buf.write_string("<g class=\"ev-flow-edges\">")
  for edge in laid.edges {
    for seg in edge.segments {
      write_svg_line(buf, "ev-flow-edge", seg.x1, seg.y1, seg.x2, seg.y2)
    }
    write_svg_arrow_polygon(
      buf,
      "ev-flow-arrow",
      edge.arrow_tip_x,
      edge.arrow_tip_y,
      edge.arrow_dir,
    )
    match edge.label {
      Some(lbl) =>
        if !lbl.is_empty() {
          write_svg_text(
            buf,
            "ev-flow-edge-label",
            edge.label_x,
            edge.label_y,
            lbl,
          )
        }
      None => ()
    }
  }
  buf.write_string("</g>")

  buf.write_string("<g class=\"ev-flow-nodes\">")
  for b in laid.boxes {
    buf.write_string("<g class=\"")
    buf.write_string(flow_node_group_class(b.kind, b.zone))
    buf.write_string("\">")
    let radius : Int32 = if b.kind == "start" || b.kind == "end" {
      14
    } else {
      4
    }
    write_svg_rect(
      buf,
      flow_box_class(b.kind, b.zone),
      b.x,
      b.y,
      b.width,
      b.height,
      radius,
      radius,
    )
    if b.kind == "gate" && b.height >= 90 {
      write_svg_rect(buf, "ev-flow-gate-cap", b.x, b.y, b.width, 6, 2, 2)
    }
    let cx = b.x + b.width / 2
    let cy = b.y + b.height / 2
    match b.note {
      Some(note_text) =>
        if !note_text.is_empty() {
          write_svg_text(buf, "ev-flow-box-label", cx, cy - 4, b.label)
          write_svg_text(buf, "ev-flow-box-note", cx, cy + 14, note_text)
        } else {
          write_svg_text(buf, "ev-flow-box-label", cx, cy + 4, b.label)
        }
      None => write_svg_text(buf, "ev-flow-box-label", cx, cy + 4, b.label)
    }
    buf.write_string("</g>")
  }
  buf.write_string("</g></svg></div></figure>")
}

///|
fn metric_tone_suffix(tone : String) -> String {
  match tone {
    "ok" => "ok"
    "warn" => "warn"
    "danger" => "danger"
    "accent" => "accent"
    _ => "neutral"
  }
}

///|
fn format_metric_value_with_unit(raw : String, unit : String?) -> String {
  match unit {
    Some(u) => if u.is_empty() { raw } else { raw + " " + u }
    None => raw
  }
}

///|
/// Renders an `ev-metrics` block with optional stacked proportional breakdown
/// bar SVG + legend and optional horizontal value/range bar chart SVG.
fn render_metrics_block(
  buf : StringBuilder,
  mb : @ir.MetricsBlock,
  state : RenderState,
) -> Unit {
  buf.write_string(
    "<figure class=\"ev-metrics-figure\"><figcaption class=\"ev-metrics-caption\">",
  )
  write_escaped_text(buf, mb.title)
  match mb.unit {
    Some(u) =>
      if !u.is_empty() {
        buf.write_string(" <span class=\"ev-metrics-unit\">(")
        write_escaped_text(buf, u)
        buf.write_string(")</span>")
      }
    None => ()
  }
  buf.write_string("</figcaption>")

  if !mb.breakdown.is_empty() {
    let bd_inputs : Array[@layout.BreakdownInput] = []
    for item in mb.breakdown {
      bd_inputs.push({
        label: item.label,
        value_milli: item.value_milli,
        raw_value: item.raw_value,
        tone: item.tone.as_str(),
      })
    }
    let laid = @layout.layout_breakdown_bar(bd_inputs)
    if !laid.segments.is_empty() {
      let svg_id = state.alloc_svg_id()
      let id_str = svg_id.to_string()
      let title_id = "ev-metrics-bd-title-" + id_str
      let desc_id = "ev-metrics-bd-desc-" + id_str

      buf.write_string("<div class=\"ev-svg-scroll\">")
      write_svg_open(
        buf,
        "ev-metrics-svg ev-metrics-breakdown-svg",
        title_id,
        desc_id,
        laid.width,
        laid.height,
      )
      buf.write_string("<title id=\"")
      buf.write_string(title_id)
      buf.write_string("\">")
      write_escaped_text(buf, mb.title)
      buf.write_string(" breakdown</title>")
      buf.write_string("<desc id=\"")
      buf.write_string(desc_id)
      buf.write_string("\">Stacked proportional breakdown bar with ")
      buf.write_string(laid.segments.length().to_string())
      buf.write_string(" segments.</desc>")

      write_svg_rect(
        buf,
        "ev-metric-track",
        laid.bar_x,
        laid.bar_y,
        laid.bar_width,
        laid.bar_height,
        3,
        3,
      )
      for seg in laid.segments {
        if seg.width > 0 {
          let seg_cls = "ev-metric-seg ev-metric-seg-" +
            metric_tone_suffix(seg.tone)
          write_svg_rect(
            buf,
            seg_cls,
            seg.x,
            seg.y,
            seg.width,
            seg.height,
            0,
            0,
          )
          if seg.width >= 52 {
            let pct_text = @layout.format_percent_tenths(seg.percent_tenths)
            write_svg_text(
              buf,
              "ev-metric-seg-pct",
              seg.x + seg.width / 2,
              seg.y + seg.height / 2 + 4,
              pct_text,
            )
          }
        }
      }
      buf.write_string("</svg></div>")

      buf.write_string("<ul class=\"ev-metric-legend\">")
      for seg in laid.segments {
        let tone_suf = metric_tone_suffix(seg.tone)
        buf.write_string(
          "<li class=\"ev-metric-legend-item\"><span class=\"ev-metric-swatch ev-metric-seg-",
        )
        buf.write_string(tone_suf)
        buf.write_string(
          "\" aria-hidden=\"true\"></span><span class=\"ev-metric-legend-label\">",
        )
        write_escaped_text(buf, seg.label)
        buf.write_string("</span><span class=\"ev-metric-legend-val\">")
        write_escaped_text(
          buf,
          format_metric_value_with_unit(seg.raw_value, mb.unit),
        )
        buf.write_string("</span><span class=\"ev-metric-legend-pct\">")
        write_escaped_text(
          buf,
          @layout.format_percent_tenths(seg.percent_tenths),
        )
        buf.write_string("</span></li>")
      }
      buf.write_string("</ul>")
    }
  }

  if !mb.bars.is_empty() {
    let bar_inputs : Array[@layout.MetricBarInput] = []
    for item in mb.bars {
      match item.value {
        @ir.MetricBarValue::Single(value_milli~, raw~) =>
          bar_inputs.push({
            label: item.label,
            min_milli: 0L,
            max_milli: value_milli,
            is_range: false,
            raw_display: raw,
            note: item.note,
            tone: item.tone.as_str(),
          })
        @ir.MetricBarValue::Range(min_milli~, max_milli~, raw_min~, raw_max~) =>
          bar_inputs.push({
            label: item.label,
            min_milli,
            max_milli,
            is_range: true,
            raw_display: raw_min + "\u{2013}" + raw_max,
            note: item.note,
            tone: item.tone.as_str(),
          })
      }
    }
    let thr_opt : @layout.MetricThresholdInput? = match mb.threshold {
      Some(t) =>
        Some({
          value_milli: t.value_milli,
          raw_value: t.raw_value,
          label: t.label,
        })
      None => None
    }
    let laid = @layout.layout_metric_bars(
      bar_inputs,
      unit?=mb.unit,
      threshold?=thr_opt,
    )
    if !laid.rows.is_empty() {
      let svg_id = state.alloc_svg_id()
      let id_str = svg_id.to_string()
      let title_id = "ev-metrics-bar-title-" + id_str
      let desc_id = "ev-metrics-bar-desc-" + id_str

      buf.write_string("<div class=\"ev-svg-scroll\">")
      write_svg_open(
        buf,
        "ev-metrics-svg ev-metrics-bars-svg",
        title_id,
        desc_id,
        laid.width,
        laid.height,
      )
      buf.write_string("<title id=\"")
      buf.write_string(title_id)
      buf.write_string("\">")
      write_escaped_text(buf, mb.title)
      buf.write_string(" bars</title>")
      buf.write_string("<desc id=\"")
      buf.write_string(desc_id)
      buf.write_string("\">Horizontal metric bar chart with ")
      buf.write_string(laid.rows.length().to_string())
      buf.write_string(" series")
      match laid.threshold {
        Some(guide) => {
          buf.write_string(" and threshold ")
          write_escaped_text(buf, guide.label)
        }
        None => ()
      }
      buf.write_string(".</desc>")

      // Subtle vertical plot axis and grid lines.
      let axis_y1 = laid.plot_y - 2
      let axis_y2 = laid.plot_y + laid.plot_height + 2
      write_svg_line(
        buf,
        "ev-metric-axis",
        laid.plot_x,
        axis_y1,
        laid.plot_x,
        axis_y2,
      )
      write_svg_line(
        buf,
        "ev-metric-grid",
        laid.plot_x + laid.plot_width / 2,
        axis_y1,
        laid.plot_x + laid.plot_width / 2,
        axis_y2,
      )
      write_svg_line(
        buf,
        "ev-metric-grid",
        laid.plot_x + laid.plot_width,
        axis_y1,
        laid.plot_x + laid.plot_width,
        axis_y2,
      )

      buf.write_string("<g class=\"ev-metric-rows\">")
      for row in laid.rows {
        let tone_suf = metric_tone_suffix(row.tone)
        write_svg_text(
          buf,
          "ev-metric-row-label",
          laid.plot_x - 12,
          row.value_label_y,
          row.label,
        )
        write_svg_rect(
          buf,
          "ev-metric-track",
          laid.plot_x,
          row.bar_y,
          laid.plot_width,
          row.bar_height,
          2,
          2,
        )
        if row.bar_width > 0 {
          let range_mod = if row.is_range { " ev-metric-bar-range" } else { "" }
          write_svg_rect(
            buf,
            "ev-metric-bar ev-metric-seg-" + tone_suf + range_mod,
            row.bar_x,
            row.bar_y,
            row.bar_width,
            row.bar_height,
            2,
            2,
          )
        }
        write_svg_text(
          buf,
          "ev-metric-val-label",
          row.value_label_x,
          row.value_label_y,
          format_metric_value_with_unit(row.raw_display, mb.unit),
        )
        match row.note {
          Some(n) =>
            if !n.is_empty() {
              write_svg_text(
                buf,
                "ev-metric-row-note",
                laid.plot_x,
                row.bar_y + row.bar_height + 14,
                n,
              )
            }
          None => ()
        }
      }
      buf.write_string("</g>")

      match laid.threshold {
        Some(guide) => {
          let line_cls = if guide.clamped {
            "ev-metric-threshold ev-metric-threshold-clamped"
          } else {
            "ev-metric-threshold"
          }
          write_svg_line(buf, line_cls, guide.x, guide.y1, guide.x, guide.y2)
          let label_y = laid.plot_y - 11
          if guide.clamped {
            // Double slash right-edge scale-break indicator.
            let bx = guide.x - 7
            let by = laid.plot_y + laid.plot_height / 2
            write_svg_line(
              buf,
              "ev-metric-break",
              bx - 2,
              by + 5,
              bx + 2,
              by - 5,
            )
            write_svg_line(
              buf,
              "ev-metric-break",
              bx + 2,
              by + 5,
              bx + 6,
              by - 5,
            )
            write_svg_text(
              buf,
              "ev-metric-threshold-label ev-metric-threshold-label-end",
              laid.width - 12,
              label_y,
              "limit -> " + guide.label,
            )
          } else {
            let third = laid.plot_width / 3
            if guide.x <= laid.plot_x + third {
              write_svg_text(
                buf,
                "ev-metric-threshold-label ev-metric-threshold-label-start",
                guide.x,
                label_y,
                guide.label,
              )
            } else if guide.x >= laid.plot_x + laid.plot_width - third {
              write_svg_text(
                buf,
                "ev-metric-threshold-label ev-metric-threshold-label-end",
                laid.width - 12,
                label_y,
                guide.label,
              )
            } else {
              write_svg_text(
                buf,
                "ev-metric-threshold-label",
                guide.x,
                label_y,
                guide.label,
              )
            }
          }
        }
        None => ()
      }
      buf.write_string("</svg></div>")
    }
  }

  buf.write_string("</figure>")
}
