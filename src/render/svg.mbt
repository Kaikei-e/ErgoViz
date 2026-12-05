///|
/// Typed inline SVG emitters. Only `<svg>`, `<title>`, `<desc>`, `<g>`,
/// `<line>`, `<rect>`, `<polygon>`, and `<text>` can be emitted, making
/// `<script>`, `<foreignObject>`, `<use>`, `xlink:href`, SMIL elements,
/// `on*` handlers, `url(#...)` markers, and inline `style="..."`
/// structurally impossible.
fn write_svg_open(
  buf : StringBuilder,
  cls : String,
  title_id : String,
  desc_id : String,
  width : Int32,
  height : Int32,
) -> Unit {
  let w_str = width.to_string()
  let h_str = height.to_string()
  buf.write_string("<svg class=\"")
  buf.write_string(cls)
  buf.write_string("\" role=\"img\" aria-labelledby=\"")
  buf.write_string(title_id)
  buf.write_char(' ')
  buf.write_string(desc_id)
  buf.write_string("\" width=\"")
  buf.write_string(w_str)
  buf.write_string("\" height=\"")
  buf.write_string(h_str)
  buf.write_string("\" viewBox=\"0 0 ")
  buf.write_string(w_str)
  buf.write_char(' ')
  buf.write_string(h_str)
  buf.write_string("\">")
}

///|
fn write_svg_rect(
  buf : StringBuilder,
  cls : String,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
  rx : Int32,
  ry : Int32,
) -> Unit {
  buf.write_string("<rect class=\"")
  buf.write_string(cls)
  buf.write_string("\" x=\"")
  buf.write_string(x.to_string())
  buf.write_string("\" y=\"")
  buf.write_string(y.to_string())
  buf.write_string("\" width=\"")
  buf.write_string(width.to_string())
  buf.write_string("\" height=\"")
  buf.write_string(height.to_string())
  buf.write_string("\" rx=\"")
  buf.write_string(rx.to_string())
  buf.write_string("\" ry=\"")
  buf.write_string(ry.to_string())
  buf.write_string("\"></rect>")
}

///|
fn write_svg_line(
  buf : StringBuilder,
  cls : String,
  x1 : Int32,
  y1 : Int32,
  x2 : Int32,
  y2 : Int32,
) -> Unit {
  buf.write_string("<line class=\"")
  buf.write_string(cls)
  buf.write_string("\" x1=\"")
  buf.write_string(x1.to_string())
  buf.write_string("\" y1=\"")
  buf.write_string(y1.to_string())
  buf.write_string("\" x2=\"")
  buf.write_string(x2.to_string())
  buf.write_string("\" y2=\"")
  buf.write_string(y2.to_string())
  buf.write_string("\"></line>")
}

///|
fn write_svg_arrow_polygon(
  buf : StringBuilder,
  cls : String,
  tip_x : Int32,
  tip_y : Int32,
  dir : String,
) -> Unit {
  let (x2, y2, x3, y3) = match dir {
    "left" => (tip_x + 8, tip_y - 4, tip_x + 8, tip_y + 4)
    "down" => (tip_x - 4, tip_y - 8, tip_x + 4, tip_y - 8)
    "up" => (tip_x - 4, tip_y + 8, tip_x + 4, tip_y + 8)
    _ => (tip_x - 8, tip_y - 4, tip_x - 8, tip_y + 4)
  }
  buf.write_string("<polygon class=\"")
  buf.write_string(cls)
  buf.write_string("\" points=\"")
  buf.write_string(tip_x.to_string())
  buf.write_char(',')
  buf.write_string(tip_y.to_string())
  buf.write_char(' ')
  buf.write_string(x2.to_string())
  buf.write_char(',')
  buf.write_string(y2.to_string())
  buf.write_char(' ')
  buf.write_string(x3.to_string())
  buf.write_char(',')
  buf.write_string(y3.to_string())
  buf.write_string("\"></polygon>")
}

///|
fn write_svg_text(
  buf : StringBuilder,
  cls : String,
  x : Int32,
  y : Int32,
  content : String,
) -> Unit {
  buf.write_string("<text class=\"")
  buf.write_string(cls)
  buf.write_string("\" x=\"")
  buf.write_string(x.to_string())
  buf.write_string("\" y=\"")
  buf.write_string(y.to_string())
  buf.write_string("\">")
  write_escaped_text(buf, content)
  buf.write_string("</text>")
}

///|
/// Renders aligned pure-integer 3-pip rating SVG paired with a surface text label.
fn render_rating_pips(buf : StringBuilder, rating : @ir.CompareRating) -> Unit {
  let (c0, c1, c2) = match rating {
    @ir.CompareRating::High(_) => ("ev-pip-on", "ev-pip-on", "ev-pip-on")
    @ir.CompareRating::Mid(_) => ("ev-pip-on", "ev-pip-on", "ev-pip-off")
    @ir.CompareRating::Low(_) => ("ev-pip-on", "ev-pip-off", "ev-pip-off")
    @ir.CompareRating::Unknown =>
      ("ev-pip-unknown", "ev-pip-unknown", "ev-pip-unknown")
  }
  buf.write_string(
    "<svg class=\"ev-pips\" width=\"44\" height=\"12\" viewBox=\"0 0 44 12\" aria-hidden=\"true\">",
  )
  write_svg_rect(buf, c0, 0, 1, 12, 10, 2, 2)
  write_svg_rect(buf, c1, 16, 1, 12, 10, 2, 2)
  write_svg_rect(buf, c2, 32, 1, 12, 10, 2, 2)
  buf.write_string("</svg>")
}

///|
fn tree_node_to_layout(node : @ir.TreeNode) -> @layout.LayoutInputNode {
  let children : Array[@layout.LayoutInputNode] = []
  for child in node.children {
    children.push(tree_node_to_layout(child))
  }
  { label: node.label, note: node.note, children, }
}

///|
fn tree_block_to_layout(tree : @ir.TreeBlock) -> @layout.LayoutInputNode {
  let children : Array[@layout.LayoutInputNode] = []
  for child in tree.children {
    children.push(tree_node_to_layout(child))
  }
  { label: tree.title, note: None, children, }
}

///|
/// Renders a compact `ev-tree` as accessible W3C SVG-AAM integer inline `<svg>`.
fn render_compact_tree_svg(
  buf : StringBuilder,
  title : String,
  layout_root : @layout.LayoutInputNode,
  svg_id : Int32,
) -> Unit {
  let laid = @layout.layout_compact_tree(layout_root)
  let node_count = @layout.tree_node_count(layout_root)
  let depth = @layout.tree_max_depth(layout_root)
  let id_str = svg_id.to_string()
  let title_id = "ev-tree-title-" + id_str
  let desc_id = "ev-tree-desc-" + id_str

  write_svg_open(buf, "ev-tree-svg", title_id, desc_id, laid.width, laid.height)

  buf.write_string("<title id=\"")
  buf.write_string(title_id)
  buf.write_string("\">")
  write_escaped_text(buf, title)
  buf.write_string("</title>")

  buf.write_string("<desc id=\"")
  buf.write_string(desc_id)
  buf.write_string("\">Tree diagram with ")
  buf.write_string(node_count.to_string())
  buf.write_string(" nodes and depth ")
  buf.write_string(depth.to_string())
  buf.write_string(" rooted at ")
  write_escaped_text(buf, title)
  buf.write_string(".</desc>")

  buf.write_string("<g class=\"ev-tree-connectors\">")
  for seg in laid.connectors {
    write_svg_line(buf, "ev-tree-edge", seg.x1, seg.y1, seg.x2, seg.y2)
  }
  buf.write_string("</g>")

  buf.write_string("<g class=\"ev-tree-nodes\">")
  for b in laid.boxes {
    let group_cls = if b.depth == 0 {
      "ev-tree-node ev-tree-node-root"
    } else {
      "ev-tree-node"
    }
    buf.write_string("<g class=\"")
    buf.write_string(group_cls)
    buf.write_string("\">")
    write_svg_rect(buf, "ev-tree-box", b.x, b.y, b.width, b.height, 6, 6)
    let cx = b.x + b.width / 2
    match b.note {
      Some(note_text) =>
        if !note_text.is_empty() {
          write_svg_text(buf, "ev-tree-box-label", cx, b.y + 22, b.label)
          write_svg_text(buf, "ev-tree-box-note", cx, b.y + 41, note_text)
        } else {
          write_svg_text(
            buf,
            "ev-tree-box-label",
            cx,
            b.y + b.height / 2 + 4,
            b.label,
          )
        }
      None =>
        write_svg_text(
          buf,
          "ev-tree-box-label",
          cx,
          b.y + b.height / 2 + 4,
          b.label,
        )
    }
    buf.write_string("</g>")
  }
  buf.write_string("</g></svg>")
}
