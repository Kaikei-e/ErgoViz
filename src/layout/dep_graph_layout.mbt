///|
const DEP_DEFAULT_MAX_NODES : Int32 = 24

///|
const DEP_SINGLE_COL_LIMIT : Int32 = 12

///|
const DEP_MARGIN : Int32 = 20

///|
const DEP_CHAR_PX : Int32 = 8

///|
const DEP_REF_MIN_W : Int32 = 136

///|
const DEP_REF_PAD_X : Int32 = 36

///|
const DEP_REF_H : Int32 = 46

///|
const DEP_REF_GAP_Y : Int32 = 10

///|
const DEP_CUR_MIN_W : Int32 = 176

///|
const DEP_CUR_PAD_X : Int32 = 40

///|
const DEP_CUR_H_MIN : Int32 = 60

///|
const DEP_CUR_PORT_STEP : Int32 = 8

///|
const DEP_CUR_PORT_PAD_Y : Int32 = 12

///|
const DEP_BUS_MIN_GAP_X : Int32 = 56

///|
const DEP_BUS_PAD_REF : Int32 = 18

///|
const DEP_BUS_PAD_CUR : Int32 = 20

///|
const DEP_BUS_LANE_STEP : Int32 = 8

///|
/// Input reference node pointing into the current ADR in the dependency graph.
#derive(Debug, Eq)
pub(all) struct DepNodeInput {
  id : String
  role : String
}

///|
/// Positioned integer node box in the auto-generated ADR dependency graph.
#derive(Debug, Eq)
pub(all) struct DepGraphNode {
  id : String
  label : String
  role : String
  x : Int32
  y : Int32
  width : Int32
  height : Int32
  is_current : Bool
}

///|
/// Directed orthogonal connector from a referenced ADR node to the current ADR box.
#derive(Debug, Eq)
pub(all) struct DepGraphEdge {
  from_id : String
  role : String
  segments : Array[ConnectorSegment]
  arrow_tip_x : Int32
  arrow_tip_y : Int32
}

///|
/// Complete deterministic pure-integer layout of the auto-generated ADR dependency graph.
#derive(Debug, Eq)
pub(all) struct DepGraphLayout {
  width : Int32
  height : Int32
  nodes : Array[DepGraphNode]
  edges : Array[DepGraphEdge]
}

///|
/// Determine whether `refs` qualifies for compact inline SVG dependency graph layout.
pub fn is_compact_dep_graph(
  refs : Array[DepNodeInput],
  max_nodes? : Int32,
) -> Bool {
  let lim = match max_nodes {
    Some(v) => v
    None => DEP_DEFAULT_MAX_NODES
  }
  if lim < 1 {
    return false
  }
  refs.length() > 0 && refs.length() <= lim
}

///|
fn dep_role_display(role : String) -> String {
  if role == "ref" {
    "references"
  } else {
    role
  }
}

///|
fn dep_column_height(count : Int32) -> Int32 {
  if count <= 0 {
    0
  } else {
    count * DEP_REF_H + (count - 1) * DEP_REF_GAP_Y
  }
}

///|
fn dep_bus_gap_for_count(count : Int32) -> Int32 {
  let max_rank = max_int(0, count / 2 - 1)
  max_int(
    DEP_BUS_MIN_GAP_X,
    DEP_BUS_PAD_REF + max_rank * DEP_BUS_LANE_STEP + DEP_BUS_PAD_CUR,
  )
}

///|
fn dep_bend_rank(index : Int32, count : Int32) -> Int32 {
  let half = count / 2
  if count % 2 == 1 {
    if index < half {
      half - 1 - index
    } else if index > half {
      index - half - 1
    } else {
      0
    }
  } else if index < half {
    half - 1 - index
  } else {
    index - half
  }
}

///|
fn compute_dep_ref_col_width(
  refs : Array[DepNodeInput],
  start : Int32,
  count : Int32,
) -> Int32 {
  let mut max_units : Int32 = 0
  for i = 0; i < count; i = i + 1 {
    let r = refs[start + i]
    let label = "[[" + r.id + "]]"
    let role_text = dep_role_display(r.role)
    max_units = max_int(max_units, estimate_text_units(label))
    max_units = max_int(max_units, estimate_text_units(role_text))
  }
  max_int(DEP_REF_MIN_W, max_units * DEP_CHAR_PX + DEP_REF_PAD_X)
}

///|
/// Lay out related ADR references pointing orthogonally into the current ADR box
/// with strictly zero crossing or overlapping connector segments.
/// Uses a single left column for `<= 12` references and balanced left/right columns
/// converging on the centered current ADR box for `> 12` references.
pub fn layout_dep_graph(
  refs : Array[DepNodeInput],
  current_label : String,
  current_status : String,
) -> DepGraphLayout {
  let cur_units = max_int(
    estimate_text_units(current_label),
    estimate_text_units(current_status),
  )
  let cur_w = max_int(DEP_CUR_MIN_W, cur_units * DEP_CHAR_PX + DEP_CUR_PAD_X)
  let n = refs.length()
  if n == 0 {
    let cur_h = DEP_CUR_H_MIN
    return {
      width: cur_w + DEP_MARGIN * 2,
      height: cur_h + DEP_MARGIN * 2,
      nodes: [
        {
          id: "current",
          label: current_label,
          role: current_status,
          x: DEP_MARGIN,
          y: DEP_MARGIN,
          width: cur_w,
          height: cur_h,
          is_current: true,
        },
      ],
      edges: [],
    }
  }

  let left_count = if n <= DEP_SINGLE_COL_LIMIT { n } else { (n + 1) / 2 }
  let right_count = n - left_count
  let max_side_k = max_int(left_count, right_count)

  let left_w = compute_dep_ref_col_width(refs, 0, left_count)
  let left_bus_gap = dep_bus_gap_for_count(left_count)
  let right_w = if right_count > 0 {
    compute_dep_ref_col_width(refs, left_count, right_count)
  } else {
    0
  }
  let right_bus_gap = if right_count > 0 {
    dep_bus_gap_for_count(right_count)
  } else {
    0
  }

  let left_col_h = dep_column_height(left_count)
  let right_col_h = dep_column_height(right_count)
  let max_col_h = max_int(left_col_h, right_col_h)
  let cur_h = max_int(
    DEP_CUR_H_MIN,
    (max_side_k - 1) * DEP_CUR_PORT_STEP + DEP_CUR_PORT_PAD_Y * 2,
  )
  let content_h = max_int(max_col_h, cur_h)
  let center_y = DEP_MARGIN + content_h / 2

  let left_x = DEP_MARGIN
  let cur_x = left_x + left_w + left_bus_gap
  let cur_y = center_y - cur_h / 2
  let right_x = cur_x + cur_w + right_bus_gap
  let total_width = if right_count > 0 {
    right_x + right_w + DEP_MARGIN
  } else {
    cur_x + cur_w + DEP_MARGIN
  }
  let total_height = content_h + DEP_MARGIN * 2

  let nodes : Array[DepGraphNode] = []
  let edges : Array[DepGraphEdge] = []

  // Emit left column nodes and non-crossing staggered orthogonal edges.
  let left_top = center_y - left_col_h / 2
  let left_ports_top = center_y - (left_count - 1) * DEP_CUR_PORT_STEP / 2
  let left_edge_x = left_x + left_w
  let row_pitch = DEP_REF_H + DEP_REF_GAP_Y
  for i = 0; i < left_count; i = i + 1 {
    let r = refs[i]
    let ny = left_top + i * row_pitch
    let ncy = ny + DEP_REF_H / 2
    let ty = left_ports_top + i * DEP_CUR_PORT_STEP
    nodes.push({
      id: r.id,
      label: "[[" + r.id + "]]",
      role: r.role,
      x: left_x,
      y: ny,
      width: left_w,
      height: DEP_REF_H,
      is_current: false,
    })
    let segs : Array[ConnectorSegment] = []
    if ncy == ty {
      push_ortho_segment(segs, left_edge_x, ncy, cur_x, ty)
    } else {
      let rank = dep_bend_rank(i, left_count)
      let bend_x = left_edge_x + DEP_BUS_PAD_REF + rank * DEP_BUS_LANE_STEP
      push_ortho_segment(segs, left_edge_x, ncy, bend_x, ncy)
      push_ortho_segment(segs, bend_x, ncy, bend_x, ty)
      push_ortho_segment(segs, bend_x, ty, cur_x, ty)
    }
    edges.push({
      from_id: r.id,
      role: r.role,
      segments: segs,
      arrow_tip_x: cur_x,
      arrow_tip_y: ty,
    })
  }

  // Emit right column nodes (when refs.length() > 12) pointing left into the current ADR.
  if right_count > 0 {
    let right_top = center_y - right_col_h / 2
    let right_ports_top = center_y - (right_count - 1) * DEP_CUR_PORT_STEP / 2
    let cur_right = cur_x + cur_w
    for i = 0; i < right_count; i = i + 1 {
      let r = refs[left_count + i]
      let ny = right_top + i * row_pitch
      let ncy = ny + DEP_REF_H / 2
      let ty = right_ports_top + i * DEP_CUR_PORT_STEP
      nodes.push({
        id: r.id,
        label: "[[" + r.id + "]]",
        role: r.role,
        x: right_x,
        y: ny,
        width: right_w,
        height: DEP_REF_H,
        is_current: false,
      })
      let segs : Array[ConnectorSegment] = []
      if ncy == ty {
        push_ortho_segment(segs, right_x, ncy, cur_right, ty)
      } else {
        let rank = dep_bend_rank(i, right_count)
        let bend_x = right_x - DEP_BUS_PAD_REF - rank * DEP_BUS_LANE_STEP
        push_ortho_segment(segs, right_x, ncy, bend_x, ncy)
        push_ortho_segment(segs, bend_x, ncy, bend_x, ty)
        push_ortho_segment(segs, bend_x, ty, cur_right, ty)
      }
      edges.push({
        from_id: r.id,
        role: r.role,
        segments: segs,
        arrow_tip_x: cur_right,
        arrow_tip_y: ty,
      })
    }
  }

  nodes.push({
    id: "current",
    label: current_label,
    role: current_status,
    x: cur_x,
    y: cur_y,
    width: cur_w,
    height: cur_h,
    is_current: true,
  })
  { width: total_width, height: total_height, nodes, edges, }
}
