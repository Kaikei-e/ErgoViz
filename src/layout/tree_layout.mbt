///|
const CHAR_PX : Int32 = 8

///|
const PAD_X : Int32 = 12

///|
const SAFETY_MARGIN_PX : Int32 = 16

///|
const MIN_BOX_W : Int32 = 88

///|
const BOX_H_LABEL_ONLY : Int32 = 36

///|
const BOX_H_WITH_NOTE : Int32 = 54

///|
const H_GAP : Int32 = 20

///|
const V_GAP : Int32 = 36

///|
const MARGIN : Int32 = 16

///|
/// Internal subtree layout state in pure integer relative coordinates.
/// All x-offsets and contours are relative to this node's horizontal center (0).
priv struct SubtreeLayout {
  label : String
  note : String?
  width : Int32
  height : Int32
  depth : Int32
  children : Array[SubtreeLayout]
  child_dx : Array[Int32]
  left_contour : Array[Int32]
  right_contour : Array[Int32]
}

///|
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a >= b {
    a
  } else {
    b
  }
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a <= b {
    a
  } else {
    b
  }
}

///|
fn compute_box_width(label : String, note : String?) -> Int32 {
  let label_units = estimate_text_units(label)
  let note_units = match note {
    Some(n) => estimate_text_units(n)
    None => 0
  }
  let units = max_int(label_units, note_units)
  let raw_w = units * CHAR_PX + PAD_X * 2 + SAFETY_MARGIN_PX
  max_int(MIN_BOX_W, raw_w)
}

///|
fn compute_box_height(note : String?) -> Int32 {
  match note {
    Some(n) => if n.is_empty() { BOX_H_LABEL_ONLY } else { BOX_H_WITH_NOTE }
    None => BOX_H_LABEL_ONLY
  }
}

///|
/// Bottom-up clean-room Reingold & Tilford (1981) contour layout in integer math.
/// Uses cumulative left/right contours across n-ary children so sibling and
/// non-adjacent cousin subtrees maintain at least `H_GAP` separation at every depth.
fn build_subtree(node : LayoutInputNode, depth : Int32) -> SubtreeLayout {
  let width = compute_box_width(node.label, node.note)
  let height = compute_box_height(node.note)
  let half_l = width / 2
  let half_r = width - half_l
  let child_count = node.children.length()
  if child_count == 0 {
    return {
      label: node.label,
      note: node.note,
      width,
      height,
      depth,
      children: [],
      child_dx: [],
      left_contour: [-half_l],
      right_contour: [half_r],
    }
  }
  let laid_children : Array[SubtreeLayout] = []
  for child in node.children {
    laid_children.push(build_subtree(child, depth + 1))
  }
  // Place children left-to-right starting with child 0 at x = 0.
  let pos : Array[Int32] = [0]
  let merged_left : Array[Int32] = []
  let merged_right : Array[Int32] = []
  let first = laid_children[0]
  for d = 0; d < first.left_contour.length(); d = d + 1 {
    merged_left.push(first.left_contour[d])
    merged_right.push(first.right_contour[d])
  }
  for i = 1; i < child_count; i = i + 1 {
    let cur = laid_children[i]
    let overlap_depth = min_int(
      merged_right.length(),
      cur.left_contour.length(),
    )
    let mut shift = merged_right[0] + H_GAP - cur.left_contour[0]
    for d = 1; d < overlap_depth; d = d + 1 {
      let required = merged_right[d] + H_GAP - cur.left_contour[d]
      if required > shift {
        shift = required
      }
    }
    pos.push(shift)
    for d = 0; d < cur.left_contour.length(); d = d + 1 {
      let cand_l = shift + cur.left_contour[d]
      let cand_r = shift + cur.right_contour[d]
      if d < merged_left.length() {
        merged_left[d] = min_int(merged_left[d], cand_l)
        merged_right[d] = max_int(merged_right[d], cand_r)
      } else {
        merged_left.push(cand_l)
        merged_right.push(cand_r)
      }
    }
  }
  // Center parent over its extreme children using exact integer division.
  let mid = (pos[0] + pos[child_count - 1]) / 2
  let child_dx : Array[Int32] = []
  for i = 0; i < child_count; i = i + 1 {
    child_dx.push(pos[i] - mid)
  }
  let left_contour : Array[Int32] = [-half_l]
  let right_contour : Array[Int32] = [half_r]
  for d = 0; d < merged_left.length(); d = d + 1 {
    left_contour.push(merged_left[d] - mid)
    right_contour.push(merged_right[d] - mid)
  }
  {
    label: node.label,
    note: node.note,
    width,
    height,
    depth,
    children: laid_children,
    child_dx,
    left_contour,
    right_contour,
  }
}

///|
fn collect_level_heights(
  node : SubtreeLayout,
  level_heights : Array[Int32],
) -> Unit {
  while level_heights.length() <= node.depth {
    level_heights.push(0)
  }
  if node.height > level_heights[node.depth] {
    level_heights[node.depth] = node.height
  }
  for child in node.children {
    collect_level_heights(child, level_heights)
  }
}

///|
fn emit_layout(
  node : SubtreeLayout,
  center_x : Int32,
  level_y : Array[Int32],
  level_heights : Array[Int32],
  boxes : Array[BoxRect],
  connectors : Array[ConnectorSegment],
) -> Unit {
  let id = boxes.length()
  let box_x = center_x - node.width / 2
  let box_y = level_y[node.depth]
  boxes.push({
    id,
    label: node.label,
    note: node.note,
    x: box_x,
    y: box_y,
    width: node.width,
    height: node.height,
    depth: node.depth,
  })
  let child_count = node.children.length()
  if child_count == 0 {
    return
  }
  let p_mid = box_x + node.width / 2
  let p_bottom = box_y + node.height
  let c_top = level_y[node.depth + 1]
  let bus_y = level_y[node.depth] + level_heights[node.depth] + V_GAP / 2
  if child_count == 1 {
    let c_mid = center_x + node.child_dx[0]
    if p_mid == c_mid {
      connectors.push({ x1: p_mid, y1: p_bottom, x2: c_mid, y2: c_top, })
    } else {
      connectors.push({ x1: p_mid, y1: p_bottom, x2: p_mid, y2: bus_y, })
      connectors.push({
        x1: min_int(p_mid, c_mid),
        y1: bus_y,
        x2: max_int(p_mid, c_mid),
        y2: bus_y,
      })
      connectors.push({ x1: c_mid, y1: bus_y, x2: c_mid, y2: c_top, })
    }
  } else {
    let first_mid = center_x + node.child_dx[0]
    let last_mid = center_x + node.child_dx[child_count - 1]
    let bus_left = min_int(p_mid, first_mid)
    let bus_right = max_int(p_mid, last_mid)
    connectors.push({ x1: p_mid, y1: p_bottom, x2: p_mid, y2: bus_y, })
    connectors.push({ x1: bus_left, y1: bus_y, x2: bus_right, y2: bus_y, })
    for i = 0; i < child_count; i = i + 1 {
      let c_mid = center_x + node.child_dx[i]
      connectors.push({ x1: c_mid, y1: bus_y, x2: c_mid, y2: c_top, })
    }
  }
  for i = 0; i < child_count; i = i + 1 {
    emit_layout(
      node.children[i],
      center_x + node.child_dx[i],
      level_y,
      level_heights,
      boxes,
      connectors,
    )
  }
}

///|
/// Lay out a tree into deterministic non-overlapping integer boxes and
/// orthogonal Manhattan connector segments using Reingold & Tilford (1981).
pub fn layout_compact_tree(root : LayoutInputNode) -> TreeLayout {
  let subtree = build_subtree(root, 0)
  let mut min_x = subtree.left_contour[0]
  let mut max_x = subtree.right_contour[0]
  for d = 1; d < subtree.left_contour.length(); d = d + 1 {
    min_x = min_int(min_x, subtree.left_contour[d])
    max_x = max_int(max_x, subtree.right_contour[d])
  }
  let level_heights : Array[Int32] = []
  collect_level_heights(subtree, level_heights)
  let level_y : Array[Int32] = []
  let mut cur_y = MARGIN
  for d = 0; d < level_heights.length(); d = d + 1 {
    level_y.push(cur_y)
    cur_y = cur_y + level_heights[d] + V_GAP
  }
  let root_center_x = MARGIN - min_x
  let boxes : Array[BoxRect] = []
  let connectors : Array[ConnectorSegment] = []
  emit_layout(subtree, root_center_x, level_y, level_heights, boxes, connectors)
  let last_depth = level_heights.length() - 1
  let total_width = max_x - min_x + MARGIN * 2
  let total_height = level_y[last_depth] + level_heights[last_depth] + MARGIN
  { width: total_width, height: total_height, boxes, connectors, }
}
