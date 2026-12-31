///|
fn flow_stage_zone(step : @ir.FlowStep) -> (String, String) {
  match step.zone {
    @ir.FlowZone::Reversible => ("ev-stage-reversible", "Reversible")
    @ir.FlowZone::Gate => ("ev-stage-gate", "Gate")
    @ir.FlowZone::Irreversible => ("ev-stage-irreversible", "Irreversible")
    @ir.FlowZone::Neutral =>
      if step.kind == @ir.FlowStepKind::Gate {
        ("ev-stage-gate", "Gate")
      } else {
        ("ev-stage-neutral", "")
      }
  }
}

///|
fn index_flow_steps(steps : Array[@ir.FlowStep]) -> Map[String, Int32] {
  let index_by_id : Map[String, Int32] = Map([])
  for idx, step in steps {
    index_by_id[step.id] = idx
  }
  index_by_id
}

///|
fn index_flow_lanes(lanes : Array[@ir.FlowLane]) -> Map[String, String] {
  let label_by_id : Map[String, String] = Map([])
  for lane in lanes {
    label_by_id[lane.id] = lane.label
  }
  label_by_id
}

///|
fn index_flow_outgoing_edges(
  edges : Array[@ir.FlowEdge],
) -> Map[String, Array[@ir.FlowEdge]] {
  let outgoing : Map[String, Array[@ir.FlowEdge]] = Map([])
  for edge in edges {
    match outgoing.get(edge.from) {
      Some(list) => list.push(edge)
      None => outgoing[edge.from] = [edge]
    }
  }
  outgoing
}

///|
fn render_flow_stage(
  buf : StringBuilder,
  steps : Array[@ir.FlowStep],
  step_index : Int32,
  has_any_zone : Bool,
  step_index_by_id : Map[String, Int32],
  lane_label_by_id : Map[String, String],
  outgoing_by_from : Map[String, Array[@ir.FlowEdge]],
) -> Unit {
  let step = steps[step_index]
  let is_last = step_index + 1 >= steps.length()
  let next_step_id : String? = if is_last {
    None
  } else {
    Some(steps[step_index + 1].id)
  }
  let outgoing = match outgoing_by_from.get(step.id) {
    Some(list) => list
    None => []
  }

  let mut has_edge_to_next = false
  let mut has_other_or_labelled = false
  for edge in outgoing {
    let is_direct_next = match next_step_id {
      Some(nid) => edge.to == nid
      None => false
    }
    if is_direct_next {
      has_edge_to_next = true
    }
    let has_label = match edge.label {
      Some(lbl) => !lbl.is_empty()
      None => false
    }
    if !is_direct_next || has_label {
      has_other_or_labelled = true
    }
  }

  let (zone_cls, zone_word) = flow_stage_zone(step)
  buf.write_string("<li class=\"ev-stage ")
  buf.write_string(zone_cls)
  buf.write_string(" ev-stage-kind-")
  buf.write_string(step.kind.as_str())
  if !is_last && !has_edge_to_next {
    buf.write_string(" ev-stage-nolink")
  }
  buf.write_string("\">")

  if has_any_zone {
    buf.write_string("<p class=\"ev-stage-zone\">")
    buf.write_string(zone_word)
    buf.write_string("</p>")
  }

  buf.write_string("<p class=\"ev-stage-label\">")
  write_escaped_text(buf, step.label)
  buf.write_string("</p>")

  match step.note {
    Some(note_text) =>
      if !note_text.is_empty() {
        buf.write_string("<p class=\"ev-stage-note\">")
        write_escaped_text(buf, note_text)
        buf.write_string("</p>")
      }
    None => ()
  }

  match step.lane {
    Some(lane_id) => {
      let lane_label = match lane_label_by_id.get(lane_id) {
        Some(lbl) => lbl
        None => lane_id
      }
      if !lane_label.is_empty() {
        buf.write_string("<p class=\"ev-stage-lane\">")
        write_escaped_text(buf, lane_label)
        buf.write_string("</p>")
      }
    }
    None => ()
  }

  if has_other_or_labelled {
    buf.write_string("<p class=\"ev-stage-next\">Next: ")
    for i, edge in outgoing {
      if i > 0 {
        buf.write_string("; ")
      }
      let target_label = match step_index_by_id.get(edge.to) {
        Some(idx) => steps[idx].label
        None => edge.to
      }
      write_escaped_text(buf, target_label)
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
    buf.write_string("</p>")
  }

  buf.write_string("</li>")
}

///|
/// Render an `ev-flow` block as a semantic ordered track list with stage
/// reversibility zones, lane annotations, and non-sequential edge labels.
fn render_flow_block(buf : StringBuilder, flow : @ir.FlowBlock) -> Unit {
  let step_count = flow.steps.length()
  let step_index_by_id = index_flow_steps(flow.steps)
  let lane_label_by_id = index_flow_lanes(flow.lanes)
  let outgoing_by_from = index_flow_outgoing_edges(flow.edges)

  let mut has_any_zone = false
  for step in flow.steps {
    let (_, zone_word) = flow_stage_zone(step)
    if !zone_word.is_empty() {
      has_any_zone = true
      break
    }
  }

  buf.write_string(
    "<figure class=\"ev-figure ev-flow-figure\"><figcaption class=\"ev-figure-caption\">",
  )
  write_escaped_text(buf, flow.title)
  buf.write_string("</figcaption><ol class=\"ev-track")
  if step_count >= 2 && step_count <= 6 {
    buf.write_string(" ev-track-row ev-track-")
    buf.write_string(step_count.to_string())
  }
  buf.write_string("\">")

  for i = 0; i < step_count; i = i + 1 {
    render_flow_stage(
      buf,
      flow.steps,
      i,
      has_any_zone,
      step_index_by_id,
      lane_label_by_id,
      outgoing_by_from,
    )
  }

  buf.write_string("</ol></figure>")
}

///|
fn metric_tone_suffix(tone : @ir.MetricTone) -> String {
  tone.as_str()
}

///|
fn write_metric_value_with_unit(
  buf : StringBuilder,
  raw : String,
  unit : String?,
) -> Unit {
  write_escaped_text(buf, raw)
  match unit {
    Some(u) =>
      if !u.is_empty() {
        buf.write_char(' ')
        write_escaped_text(buf, u)
      }
    None => ()
  }
}

///|
fn write_fixed_percent_tenths(buf : StringBuilder, tenths : Int32) -> Unit {
  let t = if tenths < 0 { 0 } else { tenths }
  let whole = t / 10
  let frac = t % 10
  buf.write_string(whole.to_string())
  buf.write_char('.')
  buf.write_string(frac.to_string())
  buf.write_char('%')
}

///|
fn write_svg_metric_rect(
  buf : StringBuilder,
  cls : String,
  x : Int32,
  width : Int32,
) -> Unit {
  buf.write_string("<rect class=\"")
  buf.write_string(cls)
  buf.write_string("\" x=\"")
  buf.write_string(x.to_string())
  buf.write_string("\" y=\"0\" width=\"")
  buf.write_string(width.to_string())
  buf.write_string("\" height=\"20\"/>")
}

///|
fn render_metrics_breakdown(
  buf : StringBuilder,
  breakdown : Array[@ir.BreakdownItem],
  unit : String?,
) -> Unit {
  let values : Array[Int64] = []
  for item in breakdown {
    values.push(item.value_milli)
  }
  let spans = @layout.breakdown_spans(values)
  let pcts = @layout.breakdown_percent_tenths(values)

  buf.write_string(
    "<svg class=\"ev-metric-stack\" viewBox=\"0 0 1000 20\" preserveAspectRatio=\"none\" aria-hidden=\"true\">",
  )
  for i, item in breakdown {
    let span = spans[i]
    if span.width > 0 {
      write_svg_metric_rect(
        buf,
        "ev-metric-seg-" + metric_tone_suffix(item.tone),
        span.x,
        span.width,
      )
    }
  }
  buf.write_string("</svg>")

  buf.write_string("<table class=\"ev-metric-table\"><tbody>")
  for i, item in breakdown {
    let tone_suf = metric_tone_suffix(item.tone)
    buf.write_string(
      "<tr><th scope=\"row\"><span class=\"ev-metric-swatch ev-metric-seg-",
    )
    buf.write_string(tone_suf)
    buf.write_string("\" aria-hidden=\"true\"></span>")
    write_escaped_text(buf, item.label)
    buf.write_string("</th><td class=\"ev-metric-num\">")
    write_metric_value_with_unit(buf, item.raw_value, unit)
    buf.write_string("</td><td class=\"ev-metric-num ev-metric-pct\">")
    write_fixed_percent_tenths(buf, pcts[i])
    buf.write_string("</td></tr>")
  }
  buf.write_string("</tbody></table>")
}

///|
fn render_metrics_bars(
  buf : StringBuilder,
  bars : Array[@ir.MetricBarItem],
  threshold : @ir.MetricThreshold?,
  unit : String?,
) -> Unit {
  let maxes : Array[Int64] = []
  for item in bars {
    let hi = match item.value {
      @ir.MetricBarValue::Single(value_milli~, ..) =>
        if value_milli > 0L {
          value_milli
        } else {
          0L
        }
      @ir.MetricBarValue::Range(min_milli~, max_milli~, ..) => {
        let lo = if min_milli > 0L { min_milli } else { 0L }
        let raw_hi = if max_milli > 0L { max_milli } else { 0L }
        if raw_hi < lo {
          lo
        } else {
          raw_hi
        }
      }
    }
    maxes.push(hi)
  }
  let thr_milli : Int64? = match threshold {
    Some(t) => Some(t.value_milli)
    None => None
  }
  let scale = @layout.bar_scale(maxes, thr_milli)

  buf.write_string("<table class=\"ev-metric-table ev-metric-bars\"><tbody>")
  for item in bars {
    buf.write_string("<tr><th scope=\"row\">")
    write_escaped_text(buf, item.label)
    match item.note {
      Some(note_text) =>
        if !note_text.is_empty() {
          buf.write_string("<span class=\"ev-metric-note\">")
          write_escaped_text(buf, note_text)
          buf.write_string("</span>")
        }
      None => ()
    }
    buf.write_string("</th><td class=\"ev-metric-cell\">")

    let (min_milli, max_milli) = match item.value {
      @ir.MetricBarValue::Single(value_milli~, ..) => (0L, value_milli)
      @ir.MetricBarValue::Range(min_milli~, max_milli~, ..) =>
        (min_milli, max_milli)
    }
    let span = @layout.bar_span(min_milli, max_milli, scale)

    buf.write_string(
      "<svg class=\"ev-metric-bar\" viewBox=\"0 0 1000 20\" preserveAspectRatio=\"none\" aria-hidden=\"true\">",
    )
    write_svg_metric_rect(buf, "ev-metric-track", 0, 1000)
    if span.width > 0 {
      write_svg_metric_rect(
        buf,
        "ev-metric-seg-" + metric_tone_suffix(item.tone),
        span.x,
        span.width,
      )
    }
    match scale.threshold_x {
      Some(tx) => {
        let tx_str = tx.to_string()
        buf.write_string("<line class=\"ev-metric-threshold\" x1=\"")
        buf.write_string(tx_str)
        buf.write_string("\" y1=\"0\" x2=\"")
        buf.write_string(tx_str)
        buf.write_string("\" y2=\"20\"/>")
      }
      None => ()
    }
    buf.write_string("</svg></td><td class=\"ev-metric-num\">")
    match item.value {
      @ir.MetricBarValue::Single(raw~, ..) =>
        write_metric_value_with_unit(buf, raw, unit)
      @ir.MetricBarValue::Range(raw_min~, raw_max~, ..) => {
        write_escaped_text(buf, raw_min)
        buf.write_char('\u{2013}')
        write_metric_value_with_unit(buf, raw_max, unit)
      }
    }
    buf.write_string("</td></tr>")
  }
  buf.write_string("</tbody></table>")

  match threshold {
    Some(t) => {
      buf.write_string("<p class=\"ev-metric-limit\">Limit: ")
      match t.label {
        Some(lbl) =>
          if !lbl.is_empty() {
            write_escaped_text(buf, lbl)
            buf.write_string(", ")
          }
        None => ()
      }
      write_metric_value_with_unit(buf, t.raw_value, unit)
      if scale.threshold_x is None {
        buf.write_string(" (beyond this scale)")
      }
      buf.write_string("</p>")
    }
    None => ()
  }
}

///|
/// Render an `ev-metrics` block with HTML tables for text/values and textless
/// normalized `0..1000` inline SVGs for geometry.
fn render_metrics_block(buf : StringBuilder, mb : @ir.MetricsBlock) -> Unit {
  buf.write_string(
    "<figure class=\"ev-figure ev-metrics-figure\"><figcaption class=\"ev-figure-caption\">",
  )
  write_escaped_text(buf, mb.title)
  match mb.unit {
    Some(u) =>
      if !u.is_empty() {
        buf.write_string(" <span class=\"ev-figure-unit\">(")
        write_escaped_text(buf, u)
        buf.write_string(")</span>")
      }
    None => ()
  }
  buf.write_string("</figcaption>")

  if !mb.breakdown.is_empty() {
    render_metrics_breakdown(buf, mb.breakdown, mb.unit)
  }
  if !mb.bars.is_empty() {
    render_metrics_bars(buf, mb.bars, mb.threshold, mb.unit)
  }

  buf.write_string("</figure>")
}
