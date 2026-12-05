///|
/// Input node for compact tree eligibility checks and tidy tree layout.
#derive(Debug, Eq)
pub(all) struct LayoutInputNode {
  label : String
  note : String?
  children : Array[LayoutInputNode]
}

///|
/// Compile-time bounds governing when a tree qualifies for compact inline SVG layout.
#derive(Debug, Eq)
pub(all) struct CompactLimits {
  max_nodes : Int32
  max_depth : Int32
  max_label_units : Int32
  max_note_units : Int32
}

///|
/// Positioned integer bounding box for a single node in a laid-out tree.
#derive(Debug, Eq)
pub(all) struct BoxRect {
  id : Int32
  label : String
  note : String?
  x : Int32
  y : Int32
  width : Int32
  height : Int32
  depth : Int32
}

///|
/// Orthogonal integer connector segment between two grid points.
#derive(Debug, Eq)
pub(all) struct ConnectorSegment {
  x1 : Int32
  y1 : Int32
  x2 : Int32
  y2 : Int32
}

///|
/// Complete deterministic integer layout of a tree in pixel coordinates.
#derive(Debug, Eq)
pub(all) struct TreeLayout {
  width : Int32
  height : Int32
  boxes : Array[BoxRect]
  connectors : Array[ConnectorSegment]
}
