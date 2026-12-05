///|
priv struct RenderState {
  mut next_tree_id : Int32
  rendered_trees : Array[Bool]
}

///|
fn render_inlines_plain_text(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
) -> Unit {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) => write_escaped_text(buf, text)
      @ir.Inline::Code(code) => write_escaped_text(buf, code)
      @ir.Inline::Strong(children) => render_inlines_plain_text(buf, children)
      @ir.Inline::Emphasis(children) => render_inlines_plain_text(buf, children)
      @ir.Inline::Link(text~, url~) => {
        ignore(url)
        render_inlines_plain_text(buf, text)
      }
      @ir.Inline::AdrRef(id) => {
        buf.write_string("[[")
        write_escaped_text(buf, id)
        buf.write_string("]]")
      }
    }
  }
}

///|
fn render_inlines(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
  inside_link : Bool,
) -> Unit {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) => write_escaped_text(buf, text)
      @ir.Inline::Code(code) => {
        buf.write_string("<code class=\"ev-inline-code\">")
        write_escaped_text(buf, code)
        buf.write_string("</code>")
      }
      @ir.Inline::Strong(children) => {
        buf.write_string("<strong>")
        render_inlines(buf, children, inside_link)
        buf.write_string("</strong>")
      }
      @ir.Inline::Emphasis(children) => {
        buf.write_string("<em>")
        render_inlines(buf, children, inside_link)
        buf.write_string("</em>")
      }
      @ir.Inline::Link(text~, url~) =>
        if inside_link {
          render_inlines_plain_text(buf, text)
        } else if is_allowed_url(url) {
          let trimmed = trim_ascii_whitespace(url)
          if is_fragment_url(trimmed) {
            buf.write_string("<a class=\"ev-link ev-link-fragment\" href=\"")
            write_escaped_attr(buf, trimmed)
            buf.write_string("\">")
          } else {
            buf.write_string("<a class=\"ev-link ev-link-external\" href=\"")
            write_escaped_attr(buf, trimmed)
            buf.write_string("\" rel=\"noopener noreferrer\">")
          }
          render_inlines(buf, text, true)
          buf.write_string("</a>")
        } else {
          buf.write_string("<span class=\"ev-blocked-link\">")
          render_inlines_plain_text(buf, text)
          buf.write_string("</span>")
        }
      @ir.Inline::AdrRef(id) => {
        buf.write_string("<span class=\"ev-adr-ref\">[[")
        write_escaped_text(buf, id)
        buf.write_string("]]</span>")
      }
    }
  }
}

///|
fn has_weak_for_compare(
  audit : @ir.AuditSummary,
  compare_index : Int32,
) -> Bool {
  if compare_index < 0 {
    return false
  }
  for sig in audit.weak_cells {
    if sig.compare_index == compare_index {
      return true
    }
  }
  false
}

///|
fn is_weak_cell(
  audit : @ir.AuditSummary,
  compare_index : Int32,
  criterion_index : Int32,
) -> Bool {
  if compare_index < 0 {
    return false
  }
  for sig in audit.weak_cells {
    if sig.compare_index == compare_index &&
      sig.criterion_index == criterion_index {
      return true
    }
  }
  false
}

///|
fn find_uncritical_verdict(
  audit : @ir.AuditSummary,
  compare_index : Int32,
) -> @ir.UncriticalVerdictSignal? {
  if compare_index < 0 {
    return None
  }
  for sig in audit.uncritical_verdicts {
    if sig.compare_index == compare_index {
      return Some(sig)
    }
  }
  None
}

///|
fn rating_class(rating : @ir.CompareRating) -> String {
  match rating {
    @ir.CompareRating::High(_) => "ev-rating-high"
    @ir.CompareRating::Mid(_) => "ev-rating-mid"
    @ir.CompareRating::Low(_) => "ev-rating-low"
    @ir.CompareRating::Unknown => "ev-rating-unknown"
  }
}

///|
fn render_compare_block(
  buf : StringBuilder,
  cmp : @ir.CompareBlock,
  compare_index : Int32,
  audit : @ir.AuditSummary,
) -> Unit {
  let verdict_label = if cmp.verdict_index >= 0 &&
    cmp.verdict_index < cmp.options.length() {
    cmp.options[cmp.verdict_index].label
  } else {
    cmp.verdict
  }
  let has_weak = has_weak_for_compare(audit, compare_index)

  buf.write_string(
    "<figure class=\"ev-compare-figure\"><div class=\"ev-table-scroll\"><table class=\"ev-compare-table\">",
  )
  buf.write_string(
    "<caption class=\"ev-compare-caption\">Decision comparison — Recommended: ",
  )
  write_escaped_text(buf, verdict_label)
  buf.write_string("</caption>")

  buf.write_string(
    "<thead><tr><th scope=\"col\" class=\"ev-col-criterion\">Criterion</th>",
  )
  for opt_idx, opt in cmp.options {
    if opt_idx == cmp.verdict_index {
      buf.write_string(
        "<th scope=\"col\" class=\"ev-col-option ev-col-verdict\"><span class=\"ev-option-label\">",
      )
      write_escaped_text(buf, opt.label)
      buf.write_string(
        "</span><span class=\"ev-verdict-badge\">Recommended</span></th>",
      )
    } else {
      buf.write_string(
        "<th scope=\"col\" class=\"ev-col-option\"><span class=\"ev-option-label\">",
      )
      write_escaped_text(buf, opt.label)
      buf.write_string("</span></th>")
    }
  }
  buf.write_string("</tr></thead><tbody>")

  for crit_idx, crit in cmp.criteria {
    buf.write_string("<tr><th scope=\"row\" class=\"ev-row-criterion\">")
    write_escaped_text(buf, crit.name)
    buf.write_string("</th>")
    for col_idx, rating in crit.ratings {
      let is_verdict_col = col_idx == cmp.verdict_index
      let weak_cell = is_verdict_col &&
        is_weak_cell(audit, compare_index, crit_idx)
      buf.write_string("<td class=\"ev-cell-rating ")
      buf.write_string(rating_class(rating))
      if is_verdict_col {
        buf.write_string(" ev-col-verdict")
      }
      if weak_cell {
        buf.write_string(" ev-cell-weak")
      }
      buf.write_string("\"><div class=\"ev-rating-cell\">")
      render_rating_pips(buf, rating)
      buf.write_string("<span class=\"ev-rating-label\">")
      write_escaped_text(buf, rating.raw_label())
      buf.write_string("</span>")
      if weak_cell {
        buf.write_string("<span class=\"ev-weak-badge\">Attention</span>")
      }
      buf.write_string("</div></td>")
    }
    buf.write_string("</tr>")
  }
  buf.write_string("</tbody></table></div>")

  // Pre-attentive budget Signal 2 is mutually exclusive per compare block:
  // emit the uncritical-verdict notice ONLY when no weak cell targets this matrix.
  if !has_weak {
    match find_uncritical_verdict(audit, compare_index) {
      Some(sig) => {
        let label = if sig.verdict_label.is_empty() {
          verdict_label
        } else {
          sig.verdict_label
        }
        buf.write_string(
          "<aside class=\"ev-audit-notice\" role=\"note\"><strong>Audit note:</strong> Recommended option \"",
        )
        write_escaped_text(buf, label)
        buf.write_string(
          "\" scores highest on all criteria while Cons / Tradeoffs is empty.</aside>",
        )
      }
      None => ()
    }
  }
  buf.write_string("</figure>")
}

///|
fn render_ortho_tree_nodes(
  buf : StringBuilder,
  nodes : Array[@ir.TreeNode],
) -> Unit {
  for node in nodes {
    buf.write_string(
      "<li class=\"ev-tree-ortho-item\"><div class=\"ev-tree-ortho-node\"><span class=\"ev-tree-label\">",
    )
    write_escaped_text(buf, node.label)
    buf.write_string("</span>")
    match node.note {
      Some(note_text) =>
        if !note_text.is_empty() {
          buf.write_string("<span class=\"ev-tree-note\">")
          write_escaped_text(buf, note_text)
          buf.write_string("</span>")
        }
      None => ()
    }
    buf.write_string("</div>")
    if !node.children.is_empty() {
      buf.write_string("<ul class=\"ev-tree-ortho\">")
      render_ortho_tree_nodes(buf, node.children)
      buf.write_string("</ul>")
    }
    buf.write_string("</li>")
  }
}

///|
fn render_tree_block(
  buf : StringBuilder,
  tree : @ir.TreeBlock,
  state : RenderState,
) -> Unit {
  if tree.is_flat_list() {
    buf.write_string(
      "<figure class=\"ev-tree-figure ev-tree-flat\"><figcaption class=\"ev-tree-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><ul class=\"ev-flat-list\">")
    for child in tree.children {
      buf.write_string(
        "<li class=\"ev-flat-item\"><span class=\"ev-tree-label\">",
      )
      write_escaped_text(buf, child.label)
      buf.write_string("</span>")
      match child.note {
        Some(note_text) =>
          if !note_text.is_empty() {
            buf.write_string("<span class=\"ev-tree-note\">")
            write_escaped_text(buf, note_text)
            buf.write_string("</span>")
          }
        None => ()
      }
      buf.write_string("</li>")
    }
    buf.write_string("</ul></figure>")
    return
  }

  let layout_root = tree_block_to_layout(tree)
  if @layout.is_compact_tree(layout_root) {
    let tree_id = state.next_tree_id
    state.next_tree_id += 1
    buf.write_string(
      "<figure class=\"ev-tree-figure ev-tree-compact\"><figcaption class=\"ev-tree-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><div class=\"ev-svg-scroll\">")
    render_compact_tree_svg(buf, tree.title, layout_root, tree_id)
    buf.write_string("</div></figure>")
  } else {
    buf.write_string(
      "<figure class=\"ev-tree-figure ev-tree-large\"><figcaption class=\"ev-tree-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><ul class=\"ev-tree-ortho\">")
    render_ortho_tree_nodes(buf, tree.children)
    buf.write_string("</ul></figure>")
  }
}

///|
fn is_hoisted_compare(doc : @ir.DocumentIR, cmp : @ir.CompareBlock) -> Bool {
  for existing in doc.compares {
    if existing == cmp {
      return true
    }
  }
  false
}

///|
fn mark_tree_rendered(
  doc : @ir.DocumentIR,
  tree : @ir.TreeBlock,
  state : RenderState,
) -> Unit {
  for i, existing in doc.trees {
    if !state.rendered_trees[i] && existing == tree {
      state.rendered_trees[i] = true
      return
    }
  }
}

///|
fn clamp_heading_level(level : Int32) -> Int32 {
  if level < 2 {
    2
  } else if level > 6 {
    6
  } else {
    level
  }
}

///|
fn render_block(
  buf : StringBuilder,
  block : @ir.Block,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  match block {
    @ir.Block::Heading(level~, text~, raw_text~) => {
      let lvl = clamp_heading_level(level)
      let tag = "h" + lvl.to_string()
      buf.write_char('<')
      buf.write_string(tag)
      buf.write_string(" class=\"ev-heading ev-")
      buf.write_string(tag)
      buf.write_string("\">")
      if text.is_empty() {
        write_escaped_text(buf, raw_text)
      } else {
        render_inlines(buf, text, false)
      }
      buf.write_string("</")
      buf.write_string(tag)
      buf.write_char('>')
    }
    @ir.Block::Paragraph(inlines) => {
      buf.write_string("<p class=\"ev-paragraph\">")
      render_inlines(buf, inlines, false)
      buf.write_string("</p>")
    }
    @ir.Block::BulletList(items) => {
      buf.write_string("<ul class=\"ev-list\">")
      for item in items {
        buf.write_string("<li>")
        render_inlines(buf, item.inlines, false)
        for child in item.children {
          render_block(buf, child, doc, state)
        }
        buf.write_string("</li>")
      }
      buf.write_string("</ul>")
    }
    @ir.Block::OrderedList(items) => {
      buf.write_string("<ol class=\"ev-list ev-list-ordered\">")
      for item in items {
        buf.write_string("<li>")
        render_inlines(buf, item.inlines, false)
        for child in item.children {
          render_block(buf, child, doc, state)
        }
        buf.write_string("</li>")
      }
      buf.write_string("</ol>")
    }
    @ir.Block::CodeBlock(lang~, code~) => {
      buf.write_string("<pre class=\"ev-code-block\"")
      if !lang.is_empty() {
        buf.write_string(" data-lang=\"")
        write_escaped_attr(buf, lang)
        buf.write_char('"')
      }
      buf.write_string("><code>")
      write_escaped_text(buf, code)
      buf.write_string("</code></pre>")
    }
    @ir.Block::Table(headers~, rows~) => {
      buf.write_string(
        "<div class=\"ev-table-scroll\"><table class=\"ev-md-table\">",
      )
      if !headers.is_empty() {
        buf.write_string("<thead><tr>")
        for cell in headers {
          buf.write_string("<th scope=\"col\">")
          render_inlines(buf, cell, false)
          buf.write_string("</th>")
        }
        buf.write_string("</tr></thead>")
      }
      buf.write_string("<tbody>")
      for row in rows {
        buf.write_string("<tr>")
        for cell in row {
          buf.write_string("<td>")
          render_inlines(buf, cell, false)
          buf.write_string("</td>")
        }
        buf.write_string("</tr>")
      }
      buf.write_string("</tbody></table></div>")
    }
    @ir.Block::Compare(cmp) =>
      if is_hoisted_compare(doc, cmp) {
        buf.write_string(
          "<p class=\"ev-compare-ref\">Decision comparison matrix is displayed in the Decision Summary above.</p>",
        )
      } else {
        render_compare_block(buf, cmp, -1, doc.audit)
      }
    @ir.Block::Tree(tree) => {
      mark_tree_rendered(doc, tree, state)
      render_tree_block(buf, tree, state)
    }
  }
}
