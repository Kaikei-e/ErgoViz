///|
const DEFAULT_MAX_NODES : Int32 = 15

///|
const DEFAULT_MAX_DEPTH : Int32 = 4

///|
const DEFAULT_MAX_LABEL_UNITS : Int32 = 24

///|
const DEFAULT_MAX_NOTE_UNITS : Int32 = 28

///|
/// Return the compile-time default eligibility bounds for compact inline SVG trees.
pub fn default_compact_limits() -> CompactLimits {
  {
    max_nodes: DEFAULT_MAX_NODES,
    max_depth: DEFAULT_MAX_DEPTH,
    max_label_units: DEFAULT_MAX_LABEL_UNITS,
    max_note_units: DEFAULT_MAX_NOTE_UNITS,
  }
}

///|
/// Count the total number of nodes in the tree rooted at `root`.
pub fn tree_node_count(root : LayoutInputNode) -> Int32 {
  let mut count = 1
  for child in root.children {
    count = count + tree_node_count(child)
  }
  count
}

///|
/// Compute the maximum edge depth of the tree rooted at `root` (root has depth 0).
pub fn tree_max_depth(root : LayoutInputNode) -> Int32 {
  if root.children.is_empty() {
    return 0
  }
  let mut max_child_depth = 0
  for child in root.children {
    let d = tree_max_depth(child)
    if d > max_child_depth {
      max_child_depth = d
    }
  }
  1 + max_child_depth
}

///|
fn node_text_within_limits(
  node : LayoutInputNode,
  limits : CompactLimits,
) -> Bool {
  if estimate_text_units(node.label) > limits.max_label_units {
    return false
  }
  match node.note {
    Some(n) =>
      if estimate_text_units(n) > limits.max_note_units {
        return false
      }
    None => ()
  }
  for child in node.children {
    if !node_text_within_limits(child, limits) {
      return false
    }
  }
  true
}

///|
/// Determine whether `root` satisfies compile-time compact inline SVG tree bounds.
pub fn is_compact_tree(root : LayoutInputNode, limits? : CompactLimits) -> Bool {
  let lim = match limits {
    Some(v) => v
    None => default_compact_limits()
  }
  if lim.max_nodes < 1 ||
    lim.max_depth < 1 ||
    lim.max_label_units < 1 ||
    lim.max_note_units < 0 {
    return false
  }
  if root.label.is_empty() || root.children.is_empty() {
    return false
  }
  let count = tree_node_count(root)
  if count > lim.max_nodes {
    return false
  }
  let depth = tree_max_depth(root)
  if depth < 1 || depth > lim.max_depth {
    return false
  }
  node_text_within_limits(root, lim)
}
