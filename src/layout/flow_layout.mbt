///|
const FLOW_DEFAULT_MAX_STEPS : Int32 = 12

///|
const FLOW_DEFAULT_MAX_LANES : Int32 = 5

///|
const FLOW_DEFAULT_MAX_LABEL_UNITS : Int32 = 40

///|
const FLOW_DEFAULT_MAX_NOTE_UNITS : Int32 = 48

///|
const FLOW_CHAR_PX : Int32 = 8

///|
const FLOW_EDGE_LABEL_CHAR_PX : Int32 = 7

///|
const FLOW_BOX_PAD_X : Int32 = 32

///|
const FLOW_BOX_SAFETY_PX : Int32 = 8

///|
const FLOW_MIN_BOX_W : Int32 = 148

///|
const FLOW_BOX_H_LABEL : Int32 = 44

///|
const FLOW_BOX_H_NOTE : Int32 = 62

///|
const FLOW_COL_GAP : Int32 = 44

///|
const FLOW_MARGIN : Int32 = 18

///|
const FLOW_LANE_GUTTER_MIN : Int32 = 108

///|
const FLOW_LANE_GUTTER_PAD : Int32 = 32

///|
const FLOW_GUTTER_GAP : Int32 = 20

///|
const FLOW_LANE_PAD_X : Int32 = 18

///|
const FLOW_LANE_PAD_Y : Int32 = 14

///|
const FLOW_LANE_ROW_GAP : Int32 = 10

///|
const FLOW_ZONE_HEADER_H : Int32 = 34

///|
const FLOW_ZONE_PAD_X : Int32 = 10

///|
const FLOW_ZONE_PAD_BOTTOM : Int32 = 12

///|
const FLOW_BYPASS_STEP : Int32 = 26

///|
const FLOW_BYPASS_PAD : Int32 = 18

///|
const FLOW_PORT_INSET : Int32 = 18

///|
/// Compile-time bounds governing when an `ev-flow` qualifies for compact SVG layout.
#derive(Debug, Eq)
pub(all) struct FlowCompactLimits {
  max_steps : Int32
  max_lanes : Int32
  max_label_units : Int32
  max_note_units : Int32
}

///|
/// Input lane definition for swimlane `ev-flow` diagrams.
#derive(Debug, Eq)
pub(all) struct FlowLaneInput {
  id : String
  label : String
}

///|
/// Input step definition for `ev-flow` diagrams.
#derive(Debug, Eq)
pub(all) struct FlowStepInput {
  id : String
  label : String
  lane : String?
  note : String?
  kind : String
  zone : String
}

///|
/// Input directed edge between two declared `ev-flow` step IDs.
#derive(Debug, Eq)
pub(all) struct FlowEdgeInput {
  from : String
  to : String
  label : String?
}

///|
/// Complete input payload for compact `ev-flow` eligibility and layout.
#derive(Debug, Eq)
pub(all) struct FlowLayoutInput {
  title : String
  lanes : Array[FlowLaneInput]
  steps : Array[FlowStepInput]
  edges : Array[FlowEdgeInput]
}

///|
/// Contiguous horizontal background band grouping adjacent non-neutral zone columns.
#derive(Debug, Eq)
pub(all) struct FlowZoneBand {
  zone : String
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
/// Positioned swimlane track spanning the left lane gutter and all step columns.
#derive(Debug, Eq)
pub(all) struct FlowLaneTrack {
  id : String
  label : String
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
/// Positioned integer bounding box for a single `ev-flow` step.
#derive(Debug, Eq)
pub(all) struct FlowStepBox {
  id : String
  label : String
  note : String?
  kind : String
  zone : String
  col : Int32
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
/// Routed orthogonal edge polyline with explicit arrowhead coordinates and label anchor.
#derive(Debug, Eq)
pub(all) struct FlowEdgePath {
  from : String
  to : String
  label : String?
  segments : Array[ConnectorSegment]
  arrow_tip_x : Int32
  arrow_tip_y : Int32
  arrow_dir : String
  label_x : Int32
  label_y : Int32
}

///|
/// Complete deterministic pure-integer layout for an `ev-flow` diagram.
#derive(Debug, Eq)
pub(all) struct FlowLayout {
  width : Int32
  height : Int32
  zones : Array[FlowZoneBand]
  lanes : Array[FlowLaneTrack]
  boxes : Array[FlowStepBox]
  edges : Array[FlowEdgePath]
}

///|
/// Return the compile-time default eligibility bounds for compact `ev-flow` SVG diagrams.
pub fn default_flow_limits() -> FlowCompactLimits {
  {
    max_steps: FLOW_DEFAULT_MAX_STEPS,
    max_lanes: FLOW_DEFAULT_MAX_LANES,
    max_label_units: FLOW_DEFAULT_MAX_LABEL_UNITS,
    max_note_units: FLOW_DEFAULT_MAX_NOTE_UNITS,
  }
}

///|
/// Determine whether `input` qualifies for compact inline SVG flow layout.
pub fn is_compact_flow(
  input : FlowLayoutInput,
  limits? : FlowCompactLimits,
) -> Bool {
  let lim = match limits {
    Some(v) => v
    None => default_flow_limits()
  }
  if lim.max_steps < 1 ||
    lim.max_lanes < 0 ||
    lim.max_label_units < 1 ||
    lim.max_note_units < 0 {
    return false
  }
  if input.steps.is_empty() || input.steps.length() > lim.max_steps {
    return false
  }
  if input.lanes.length() > lim.max_lanes {
    return false
  }
  for lane in input.lanes {
    if estimate_text_units(lane.label) > lim.max_label_units {
      return false
    }
  }
  for step in input.steps {
    if estimate_text_units(step.label) > lim.max_label_units {
      return false
    }
    match step.note {
      Some(n) => if estimate_text_units(n) > lim.max_note_units { return false }
      None => ()
    }
  }
  for edge in input.edges {
    match edge.label {
      Some(lbl) =>
        if estimate_text_units(lbl) > lim.max_label_units {
          return false
        }
      None => ()
    }
  }
  true
}

///|
/// Append a normalized non-degenerate orthogonal segment (`x1 <= x2` and `y1 <= y2`).
fn push_ortho_segment(
  segs : Array[ConnectorSegment],
  x1 : Int32,
  y1 : Int32,
  x2 : Int32,
  y2 : Int32,
) -> Unit {
  if x1 == x2 && y1 == y2 {
    return
  }
  if x1 == x2 {
    segs.push({ x1, y1: min_int(y1, y2), x2, y2: max_int(y1, y2), })
  } else {
    segs.push({ x1: min_int(x1, x2), y1, x2: max_int(x1, x2), y2, })
  }
}

///|
fn has_non_empty_text(text : String?) -> Bool {
  match text {
    Some(s) => !s.is_empty()
    None => false
  }
}

///|
fn is_active_zone(zone : String) -> Bool {
  !zone.is_empty() && zone != "neutral"
}

///|
fn compute_flow_step_width(step : FlowStepInput) -> Int32 {
  let label_units = estimate_text_units(step.label)
  let note_units = match step.note {
    Some(n) => estimate_text_units(n)
    None => 0
  }
  let units = max_int(label_units, note_units)
  let raw_w = units * FLOW_CHAR_PX + FLOW_BOX_PAD_X + FLOW_BOX_SAFETY_PX
  max_int(FLOW_MIN_BOX_W, raw_w)
}

///|
fn compute_flow_step_height(step : FlowStepInput) -> Int32 {
  if has_non_empty_text(step.note) {
    FLOW_BOX_H_NOTE
  } else {
    FLOW_BOX_H_LABEL
  }
}

///|
fn find_step_index(steps : Array[FlowStepInput], id : String) -> Int32 {
  for i = 0; i < steps.length(); i = i + 1 {
    if steps[i].id == id {
      return i
    }
  }
  -1
}

///|
fn find_lane_index(lanes : Array[FlowLaneInput], lane_id : String?) -> Int32 {
  match lane_id {
    Some(target) => {
      for i = 0; i < lanes.length(); i = i + 1 {
        if lanes[i].id == target {
          return i
        }
      }
      0
    }
    None => 0
  }
}

///|
fn is_spanning_gate(step : FlowStepInput, lane_count : Int32) -> Bool {
  lane_count > 0 && step.kind == "gate" && step.lane is None
}

///|
fn assign_bypass_ranks(
  spans : Array[Int32],
  edge_indices : Array[Int32],
) -> Array[Int32] {
  let m = edge_indices.length()
  let order : Array[Int32] = []
  for i = 0; i < m; i = i + 1 {
    order.push(i)
  }
  // Insertion sort by ascending span, tie-broken by original edge index.
  for i = 1; i < m; i = i + 1 {
    let key = order[i]
    let mut j = i - 1
    while j >= 0 {
      let prev = order[j]
      let prev_greater = spans[prev] > spans[key] ||
        (spans[prev] == spans[key] && edge_indices[prev] > edge_indices[key])
      if prev_greater {
        order[j + 1] = prev
        j = j - 1
      } else {
        break
      }
    }
    order[j + 1] = key
  }
  let ranks : Array[Int32] = Array::make(m, 0)
  for rank = 0; rank < m; rank = rank + 1 {
    ranks[order[rank]] = rank
  }
  ranks
}

///|
fn compute_port_x(
  box_rect : FlowStepBox,
  slot : Int32,
  total_slots : Int32,
) -> Int32 {
  if total_slots <= 1 {
    return box_rect.x + box_rect.width / 2
  }
  let usable = max_int(0, box_rect.width - FLOW_PORT_INSET * 2)
  box_rect.x + FLOW_PORT_INSET + usable * slot / (total_slots - 1)
}

///|
priv struct ValidFlowEdge {
  from_idx : Int32
  to_idx : Int32
  from_id : String
  to_id : String
  label : String?
}

///|
/// Lay out an `ev-flow` into deterministic pure-integer coordinates with
/// swimlane tracks, vertically spanning gates, contiguous non-neutral zone
/// bands, and non-overlapping orthogonal bypass routing.
pub fn layout_compact_flow(input : FlowLayoutInput) -> FlowLayout {
  let n = input.steps.length()
  if n == 0 {
    return { width: 0, height: 0, zones: [], lanes: [], boxes: [], edges: [], }
  }
  let lane_count = input.lanes.length()
  let has_lanes = lane_count > 0

  // Resolve valid edges in source order, ignoring unknown step IDs safely.
  let valid_edges : Array[ValidFlowEdge] = []
  for e in input.edges {
    let fi = find_step_index(input.steps, e.from)
    let ti = find_step_index(input.steps, e.to)
    if fi >= 0 && ti >= 0 {
      valid_edges.push({
        from_idx: fi,
        to_idx: ti,
        from_id: e.from,
        to_id: e.to,
        label: e.label,
      })
    }
  }

  // Classify bypass edges to reserve dedicated top and bottom routing tracks.
  let top_edge_pos : Array[Int32] = []
  let top_spans : Array[Int32] = []
  let bot_edge_pos : Array[Int32] = []
  let bot_spans : Array[Int32] = []
  let top_port_counts : Array[Int32] = Array::make(n, 0)
  let bot_port_counts : Array[Int32] = Array::make(n, 0)
  for ei = 0; ei < valid_edges.length(); ei = ei + 1 {
    let ve = valid_edges[ei]
    if ve.to_idx == ve.from_idx {
      top_edge_pos.push(ei)
      top_spans.push(0)
      top_port_counts[ve.from_idx] = top_port_counts[ve.from_idx] + 2
    } else if ve.to_idx > ve.from_idx + 1 {
      top_edge_pos.push(ei)
      top_spans.push(ve.to_idx - ve.from_idx)
      top_port_counts[ve.from_idx] = top_port_counts[ve.from_idx] + 1
      top_port_counts[ve.to_idx] = top_port_counts[ve.to_idx] + 1
    } else if ve.to_idx < ve.from_idx {
      bot_edge_pos.push(ei)
      bot_spans.push(ve.from_idx - ve.to_idx)
      bot_port_counts[ve.from_idx] = bot_port_counts[ve.from_idx] + 1
      bot_port_counts[ve.to_idx] = bot_port_counts[ve.to_idx] + 1
    }
  }
  let top_ranks = assign_bypass_ranks(top_spans, top_edge_pos)
  let bot_ranks = assign_bypass_ranks(bot_spans, bot_edge_pos)
  let edge_track_rank : Array[Int32] = Array::make(valid_edges.length(), -1)
  for k = 0; k < top_edge_pos.length(); k = k + 1 {
    edge_track_rank[top_edge_pos[k]] = top_ranks[k]
  }
  for k = 0; k < bot_edge_pos.length(); k = k + 1 {
    edge_track_rank[bot_edge_pos[k]] = bot_ranks[k]
  }

  // Per-column widths sized from UAX #11 display units with generous CJK safety margins.
  let col_w : Array[Int32] = []
  let base_h : Array[Int32] = []
  let mut has_zones = false
  for step in input.steps {
    col_w.push(compute_flow_step_width(step))
    base_h.push(compute_flow_step_height(step))
    if is_active_zone(step.zone) {
      has_zones = true
    }
  }

  // Per-gap horizontal spacing widened for labeled adjacent forward edges.
  let col_gaps : Array[Int32] = if n > 1 {
    Array::make(n - 1, FLOW_COL_GAP)
  } else {
    []
  }
  for ve in valid_edges {
    if ve.to_idx == ve.from_idx + 1 {
      match ve.label {
        Some(lbl) =>
          if !lbl.is_empty() {
            let needed = estimate_text_units(lbl) * FLOW_EDGE_LABEL_CHAR_PX + 28
            col_gaps[ve.from_idx] = max_int(col_gaps[ve.from_idx], needed)
          }
        None => ()
      }
    }
  }

  // Compute left gutter (when swimlanes exist) and column x-positions.
  let mut gutter_w : Int32 = 0
  if has_lanes {
    let mut max_lane_units : Int32 = 0
    for lane in input.lanes {
      max_lane_units = max_int(max_lane_units, estimate_text_units(lane.label))
    }
    gutter_w = max_int(
      FLOW_LANE_GUTTER_MIN,
      max_lane_units * FLOW_CHAR_PX + FLOW_LANE_GUTTER_PAD,
    )
  }
  let left_pad = if has_zones && !has_lanes { FLOW_ZONE_PAD_X } else { 0 }
  let first_col_x = if has_lanes {
    FLOW_MARGIN + gutter_w + FLOW_GUTTER_GAP
  } else {
    FLOW_MARGIN + left_pad
  }
  let col_x : Array[Int32] = []
  let mut cur_x = first_col_x
  for i = 0; i < n; i = i + 1 {
    col_x.push(cur_x)
    cur_x = cur_x + col_w[i]
    if i + 1 < n {
      cur_x = cur_x + col_gaps[i]
    }
  }
  let cols_right = cur_x

  // Compute vertical geometry (top bypass channels, zone header, lanes/row, bottom bypasses).
  let num_top = top_edge_pos.length()
  let num_bot = bot_edge_pos.length()
  let top_tracks_h = if num_top > 0 {
    num_top * FLOW_BYPASS_STEP + FLOW_BYPASS_PAD
  } else {
    0
  }
  let bot_tracks_h = if num_bot > 0 {
    num_bot * FLOW_BYPASS_STEP + FLOW_BYPASS_PAD
  } else {
    0
  }
  let zone_top = FLOW_MARGIN + top_tracks_h
  let content_top = zone_top + (if has_zones { FLOW_ZONE_HEADER_H } else { 0 })

  let lane_tracks : Array[FlowLaneTrack] = []
  let lane_y : Array[Int32] = []
  let lane_h : Array[Int32] = []
  let mut content_bottom = content_top
  let mut total_width : Int32 = 0

  if has_lanes {
    let lane_content_h : Array[Int32] = Array::make(
      lane_count,
      FLOW_BOX_H_LABEL,
    )
    for i = 0; i < n; i = i + 1 {
      let step = input.steps[i]
      if is_spanning_gate(step, lane_count) {
        if lane_count == 1 {
          lane_content_h[0] = max_int(lane_content_h[0], base_h[i])
        }
      } else {
        let r = find_lane_index(input.lanes, step.lane)
        lane_content_h[r] = max_int(lane_content_h[r], base_h[i])
      }
    }
    let track_w = cols_right + FLOW_LANE_PAD_X - FLOW_MARGIN
    let mut cur_y = content_top
    for r = 0; r < lane_count; r = r + 1 {
      let h = lane_content_h[r] + FLOW_LANE_PAD_Y * 2
      lane_y.push(cur_y)
      lane_h.push(h)
      lane_tracks.push({
        id: input.lanes[r].id,
        label: input.lanes[r].label,
        x: FLOW_MARGIN,
        y: cur_y,
        width: track_w,
        height: h,
      })
      cur_y = cur_y + h
      if r + 1 < lane_count {
        cur_y = cur_y + FLOW_LANE_ROW_GAP
      }
    }
    content_bottom = cur_y
    total_width = FLOW_MARGIN + track_w + FLOW_MARGIN
  } else {
    let mut single_row_h = FLOW_BOX_H_LABEL
    for i = 0; i < n; i = i + 1 {
      single_row_h = max_int(single_row_h, base_h[i])
    }
    content_bottom = content_top + single_row_h
    let right_pad = if has_zones { FLOW_ZONE_PAD_X } else { 0 }
    total_width = cols_right + right_pad + FLOW_MARGIN
  }

  // Place step boxes.
  let boxes : Array[FlowStepBox] = []
  let single_row_h = content_bottom - content_top
  for i = 0; i < n; i = i + 1 {
    let step = input.steps[i]
    let (by, bh) = if has_lanes {
      if is_spanning_gate(step, lane_count) {
        let span_top = lane_y[0] + FLOW_LANE_PAD_Y
        let span_bottom = lane_y[lane_count - 1] +
          lane_h[lane_count - 1] -
          FLOW_LANE_PAD_Y
        (span_top, span_bottom - span_top)
      } else {
        let r = find_lane_index(input.lanes, step.lane)
        let h = base_h[i]
        (lane_y[r] + (lane_h[r] - h) / 2, h)
      }
    } else {
      let h = base_h[i]
      (content_top + (single_row_h - h) / 2, h)
    }
    boxes.push({
      id: step.id,
      label: step.label,
      note: step.note,
      kind: step.kind,
      zone: step.zone,
      col: i,
      x: col_x[i],
      y: by,
      width: col_w[i],
      height: bh,
    })
  }

  // Build contiguous non-neutral zone bands.
  let zones : Array[FlowZoneBand] = []
  let zone_bottom = content_bottom +
    (if has_zones { FLOW_ZONE_PAD_BOTTOM } else { 0 })
  let mut zi : Int32 = 0
  while zi < n {
    let z = input.steps[zi].zone
    if !is_active_zone(z) {
      zi = zi + 1
      continue
    }
    let start = zi
    while zi + 1 < n && input.steps[zi + 1].zone == z {
      zi = zi + 1
    }
    let end = zi
    let bx = col_x[start] - FLOW_ZONE_PAD_X
    let br = col_x[end] + col_w[end] + FLOW_ZONE_PAD_X
    zones.push({
      zone: z,
      x: bx,
      y: zone_top,
      width: br - bx,
      height: zone_bottom - zone_top,
    })
    zi = zi + 1
  }

  // Route orthogonal edges with zero box-interior crossings.
  let top_port_used : Array[Int32] = Array::make(n, 0)
  let bot_port_used : Array[Int32] = Array::make(n, 0)
  let edges : Array[FlowEdgePath] = []
  for ei = 0; ei < valid_edges.length(); ei = ei + 1 {
    let ve = valid_edges[ei]
    let src = boxes[ve.from_idx]
    let dst = boxes[ve.to_idx]
    let segs : Array[ConnectorSegment] = []
    if ve.to_idx == ve.from_idx + 1 {
      let sx = src.x + src.width
      let dx = dst.x
      let src_span = is_spanning_gate(input.steps[ve.from_idx], lane_count)
      let dst_span = is_spanning_gate(input.steps[ve.to_idx], lane_count)
      let src_cy = src.y + src.height / 2
      let dst_cy = dst.y + dst.height / 2
      let sy = if src_span && !dst_span { dst_cy } else { src_cy }
      let dy = if dst_span && !src_span { src_cy } else { dst_cy }
      if sy == dy {
        push_ortho_segment(segs, sx, sy, dx, dy)
        edges.push({
          from: ve.from_id,
          to: ve.to_id,
          label: ve.label,
          segments: segs,
          arrow_tip_x: dx,
          arrow_tip_y: dy,
          arrow_dir: "right",
          label_x: (sx + dx) / 2,
          label_y: sy - 8,
        })
      } else {
        let mid_x = sx + (dx - sx) / 2
        push_ortho_segment(segs, sx, sy, mid_x, sy)
        push_ortho_segment(segs, mid_x, sy, mid_x, dy)
        push_ortho_segment(segs, mid_x, dy, dx, dy)
        edges.push({
          from: ve.from_id,
          to: ve.to_id,
          label: ve.label,
          segments: segs,
          arrow_tip_x: dx,
          arrow_tip_y: dy,
          arrow_dir: "right",
          label_x: mid_x,
          label_y: (sy + dy) / 2 - 6,
        })
      }
    } else if ve.to_idx == ve.from_idx {
      let rank = edge_track_rank[ei]
      let track_y = zone_top - FLOW_BYPASS_PAD - rank * FLOW_BYPASS_STEP
      let s_slot = top_port_used[ve.from_idx]
      top_port_used[ve.from_idx] = s_slot + 2
      let total_p = top_port_counts[ve.from_idx]
      let sx = compute_port_x(src, s_slot, total_p)
      let dx = compute_port_x(dst, s_slot + 1, total_p)
      push_ortho_segment(segs, sx, src.y, sx, track_y)
      push_ortho_segment(segs, sx, track_y, dx, track_y)
      push_ortho_segment(segs, dx, track_y, dx, dst.y)
      edges.push({
        from: ve.from_id,
        to: ve.to_id,
        label: ve.label,
        segments: segs,
        arrow_tip_x: dx,
        arrow_tip_y: dst.y,
        arrow_dir: "down",
        label_x: (sx + dx) / 2,
        label_y: track_y - 6,
      })
    } else if ve.to_idx > ve.from_idx + 1 {
      let rank = edge_track_rank[ei]
      let track_y = zone_top - FLOW_BYPASS_PAD - rank * FLOW_BYPASS_STEP
      let s_slot = top_port_used[ve.from_idx]
      top_port_used[ve.from_idx] = s_slot + 1
      let d_slot = top_port_used[ve.to_idx]
      top_port_used[ve.to_idx] = d_slot + 1
      let sx = compute_port_x(src, s_slot, top_port_counts[ve.from_idx])
      let dx = compute_port_x(dst, d_slot, top_port_counts[ve.to_idx])
      push_ortho_segment(segs, sx, src.y, sx, track_y)
      push_ortho_segment(segs, sx, track_y, dx, track_y)
      push_ortho_segment(segs, dx, track_y, dx, dst.y)
      edges.push({
        from: ve.from_id,
        to: ve.to_id,
        label: ve.label,
        segments: segs,
        arrow_tip_x: dx,
        arrow_tip_y: dst.y,
        arrow_dir: "down",
        label_x: (sx + dx) / 2,
        label_y: track_y - 6,
      })
    } else {
      let rank = edge_track_rank[ei]
      let track_y = zone_bottom + FLOW_BYPASS_PAD + rank * FLOW_BYPASS_STEP
      let s_slot = bot_port_used[ve.from_idx]
      bot_port_used[ve.from_idx] = s_slot + 1
      let d_slot = bot_port_used[ve.to_idx]
      bot_port_used[ve.to_idx] = d_slot + 1
      let sx = compute_port_x(src, s_slot, bot_port_counts[ve.from_idx])
      let dx = compute_port_x(dst, d_slot, bot_port_counts[ve.to_idx])
      let src_bot = src.y + src.height
      let dst_bot = dst.y + dst.height
      push_ortho_segment(segs, sx, src_bot, sx, track_y)
      push_ortho_segment(segs, sx, track_y, dx, track_y)
      push_ortho_segment(segs, dx, track_y, dx, dst_bot)
      edges.push({
        from: ve.from_id,
        to: ve.to_id,
        label: ve.label,
        segments: segs,
        arrow_tip_x: dx,
        arrow_tip_y: dst_bot,
        arrow_dir: "up",
        label_x: (sx + dx) / 2,
        label_y: track_y + 14,
      })
    }
  }

  let total_height = zone_bottom + bot_tracks_h + FLOW_MARGIN
  {
    width: total_width,
    height: total_height,
    zones,
    lanes: lane_tracks,
    boxes,
    edges,
  }
}
