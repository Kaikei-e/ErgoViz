///|
fn span_key(span : @ir.Span) -> String {
  "\{span.line}:\{span.col}"
}

///|
fn[T] push_span_bucket(
  index : Map[String, Array[T]],
  span : @ir.Span,
  item : T,
) -> Unit {
  let key = span_key(span)
  match index.get(key) {
    Some(bucket) => bucket.push(item)
    None => index[key] = [item]
  }
}

///|
fn[T : Eq] span_bucket_contains(
  index : Map[String, Array[T]],
  span : @ir.Span,
  target : T,
) -> Bool {
  match index.get(span_key(span)) {
    Some(bucket) => {
      for existing in bucket {
        if existing == target {
          return true
        }
      }
      false
    }
    None => false
  }
}

///|
/// Per-document monotonic SVG accessibility ID counter and pre-indexed lookup
/// tables built once per `render_html` call.
priv struct RenderState {
  mut next_svg_id : Int32
  hoisted_compares : Map[String, Array[@ir.CompareBlock]]
  weak_counts : Map[Int32, Int32]
  weak_cell_set : Map[String, Bool]
  uncritical_by_compare : Map[Int32, @ir.UncriticalVerdictSignal]
}

///|
fn RenderState::new(doc : @ir.DocumentIR) -> RenderState {
  let hoisted_compares : Map[String, Array[@ir.CompareBlock]] = Map([])
  for cmp in doc.compares {
    push_span_bucket(hoisted_compares, cmp.span, cmp)
  }
  let weak_counts : Map[Int32, Int32] = Map([])
  let weak_cell_set : Map[String, Bool] = Map([])
  for sig in doc.audit.weak_cells {
    if sig.compare_index >= 0 {
      let prev = match weak_counts.get(sig.compare_index) {
        Some(n) => n
        None => 0
      }
      weak_counts[sig.compare_index] = prev + 1
      weak_cell_set["\{sig.compare_index}:\{sig.criterion_index}"] = true
    }
  }
  let uncritical_by_compare : Map[Int32, @ir.UncriticalVerdictSignal] = Map([])
  for sig in doc.audit.uncritical_verdicts {
    if sig.compare_index >= 0 &&
      !uncritical_by_compare.contains(sig.compare_index) {
      uncritical_by_compare[sig.compare_index] = sig
    }
  }
  {
    next_svg_id: 1,
    hoisted_compares,
    weak_counts,
    weak_cell_set,
    uncritical_by_compare,
  }
}

///|
fn RenderState::alloc_svg_id(self : RenderState) -> Int32 {
  let id = self.next_svg_id
  self.next_svg_id += 1
  id
}

///|
fn write_inlines_raw_plain(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
) -> Unit {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) => buf.write_string(text)
      @ir.Inline::Code(code) => buf.write_string(code)
      @ir.Inline::Strong(children) => write_inlines_raw_plain(buf, children)
      @ir.Inline::Emphasis(children) => write_inlines_raw_plain(buf, children)
      @ir.Inline::Link(text~, url~) => {
        ignore(url)
        write_inlines_raw_plain(buf, text)
      }
      @ir.Inline::AdrRef(id) => {
        buf.write_string("[[")
        buf.write_string(id)
        buf.write_string("]]")
      }
    }
  }
}

///|
fn inlines_plain_string(inlines : Array[@ir.Inline]) -> String {
  let buf = StringBuilder()
  write_inlines_raw_plain(buf, inlines)
  buf.to_string()
}

///|
fn is_bold_lead_delimiter(ch : Char) -> Bool {
  ch == '。' || ch == '：' || ch == ':' || ch == '.'
}

///|
fn strip_leading_ascii_space(s : String) -> String {
  let len = s.length()
  let mut start : Int32 = 0
  while start < len {
    let cu = s.code_unit_at(start).to_int()
    if cu == 0x20 || cu == 0x09 {
      start += 1
    } else {
      break
    }
  }
  if start == 0 {
    return s
  }
  let buf = StringBuilder(capacity=len - start)
  let mut i = start
  while i < len {
    let (cp, next_i) = next_unicode_scalar(s, i)
    buf.write_char(cp.unsafe_to_char())
    i = next_i
  }
  buf.to_string()
}

///|
fn has_visible_inlines(inlines : Array[@ir.Inline]) -> Bool {
  for item in inlines {
    match item {
      @ir.Inline::Text(text) =>
        if !trim_ascii_whitespace(text).is_empty() {
          return true
        }
      @ir.Inline::Code(code) => if !code.is_empty() { return true }
      @ir.Inline::Strong(children) | @ir.Inline::Emphasis(children) =>
        if has_visible_inlines(children) {
          return true
        }
      @ir.Inline::Link(text~, url~) => {
        ignore(url)
        if has_visible_inlines(text) {
          return true
        }
      }
      @ir.Inline::AdrRef(id) => if !id.is_empty() { return true }
    }
  }
  false
}

///|
/// Splits a list item that starts with a short `Inline::Strong` lead phrase
/// terminated by a single delimiter (`。`, `：`, `:`, `.`) into `(lead, rest)`
/// for two-column rendering when trailing inline text or child blocks exist.
fn split_bold_lead_for_render(
  inlines : Array[@ir.Inline],
  has_children : Bool,
) -> (Array[@ir.Inline], Array[@ir.Inline])? {
  if inlines.is_empty() {
    return None
  }
  let lead_inlines = match inlines[0] {
    @ir.Inline::Strong(children) => children
    _ => return None
  }
  let lead_plain = inlines_plain_string(lead_inlines)
  if lead_plain.is_empty() {
    return None
  }
  let mut prev_ch : Char = ' '
  let mut last_ch : Char = ' '
  let mut char_count : Int32 = 0
  for ch in lead_plain {
    prev_ch = last_ch
    last_ch = ch
    char_count += 1
  }
  if char_count <= 1 ||
    !is_bold_lead_delimiter(last_ch) ||
    is_bold_lead_delimiter(prev_ch) {
    return None
  }
  if @layout.estimate_text_units(lead_plain) > 40 {
    return None
  }
  let rest : Array[@ir.Inline] = []
  let mut trimmed_first = false
  for i = 1; i < inlines.length(); i = i + 1 {
    let item = inlines[i]
    if !trimmed_first {
      trimmed_first = true
      match item {
        @ir.Inline::Text(text) => {
          let stripped = strip_leading_ascii_space(text)
          if !stripped.is_empty() {
            rest.push(@ir.Inline::Text(stripped))
          }
        }
        _ => rest.push(item)
      }
    } else {
      rest.push(item)
    }
  }
  if !has_visible_inlines(rest) && !has_children {
    return None
  }
  Some((lead_inlines, rest))
}

///|
fn should_render_lead_list(items : Array[@ir.ListItem]) -> Bool {
  if items.length() < 2 {
    return false
  }
  let mut matched : Int32 = 0
  for item in items {
    match split_bold_lead_for_render(item.inlines, !item.children.is_empty()) {
      Some(_) => matched += 1
      None => ()
    }
  }
  matched * 2 >= items.length()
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
fn count_weak_for_compare(state : RenderState, compare_index : Int32) -> Int32 {
  if compare_index < 0 {
    return 0
  }
  match state.weak_counts.get(compare_index) {
    Some(count) => count
    None => 0
  }
}

///|
fn has_weak_for_compare(state : RenderState, compare_index : Int32) -> Bool {
  count_weak_for_compare(state, compare_index) > 0
}

///|
fn is_weak_cell(
  state : RenderState,
  compare_index : Int32,
  criterion_index : Int32,
) -> Bool {
  if compare_index < 0 {
    return false
  }
  state.weak_cell_set.contains("\{compare_index}:\{criterion_index}")
}

///|
fn find_uncritical_verdict(
  state : RenderState,
  compare_index : Int32,
) -> @ir.UncriticalVerdictSignal? {
  if compare_index < 0 {
    return None
  }
  state.uncritical_by_compare.get(compare_index)
}

///|
fn compare_verdict_label(cmp : @ir.CompareBlock) -> String {
  if cmp.verdict_index >= 0 && cmp.verdict_index < cmp.options.length() {
    cmp.options[cmp.verdict_index].label
  } else {
    cmp.verdict
  }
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
  state : RenderState,
) -> Unit {
  let verdict_label = compare_verdict_label(cmp)
  let has_weak = has_weak_for_compare(state, compare_index)

  buf.write_string(
    "<figure class=\"ev-compare-figure\"><div class=\"ev-table-scroll\"><table class=\"ev-compare-table\">",
  )
  buf.write_string(
    "<caption class=\"ev-compare-caption\">Decision comparison (Recommended: ",
  )
  write_escaped_text(buf, verdict_label)
  buf.write_string(")</caption>")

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
        is_weak_cell(state, compare_index, crit_idx)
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
    match find_uncritical_verdict(state, compare_index) {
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
    let svg_id = state.alloc_svg_id()
    buf.write_string(
      "<figure class=\"ev-tree-figure ev-tree-compact\"><figcaption class=\"ev-tree-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><div class=\"ev-svg-scroll\">")
    render_compact_tree_svg(buf, tree.title, layout_root, svg_id)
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
fn is_hoisted_compare(state : RenderState, cmp : @ir.CompareBlock) -> Bool {
  span_bucket_contains(state.hoisted_compares, cmp.span, cmp)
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
fn render_bullet_list(
  buf : StringBuilder,
  items : Array[@ir.ListItem],
  state : RenderState,
  allow_lead_list : Bool,
  omit_hoisted_compare_ref : Bool,
) -> Unit {
  if allow_lead_list && should_render_lead_list(items) {
    buf.write_string("<ul class=\"ev-list ev-lead-list\">")
    for item in items {
      match
        split_bold_lead_for_render(item.inlines, !item.children.is_empty()) {
        Some((lead, rest)) => {
          buf.write_string(
            "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>",
          )
          render_inlines(buf, lead, false)
          buf.write_string("</strong></div><div class=\"ev-lead-val\">")
          if has_visible_inlines(rest) {
            render_inlines(buf, rest, false)
          }
          for child in item.children {
            render_block(buf, child, state, false, omit_hoisted_compare_ref)
          }
          buf.write_string("</div></li>")
        }
        None => {
          buf.write_string(
            "<li class=\"ev-lead-row ev-lead-row-plain\"><div class=\"ev-lead-val\">",
          )
          render_inlines(buf, item.inlines, false)
          for child in item.children {
            render_block(buf, child, state, false, omit_hoisted_compare_ref)
          }
          buf.write_string("</div></li>")
        }
      }
    }
    buf.write_string("</ul>")
    return
  }

  buf.write_string("<ul class=\"ev-list\">")
  for item in items {
    buf.write_string("<li>")
    render_inlines(buf, item.inlines, false)
    for child in item.children {
      render_block(buf, child, state, false, omit_hoisted_compare_ref)
    }
    buf.write_string("</li>")
  }
  buf.write_string("</ul>")
}

///|
fn render_block(
  buf : StringBuilder,
  block : @ir.Block,
  state : RenderState,
  allow_lead_list : Bool,
  omit_hoisted_compare_ref : Bool,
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
    @ir.Block::BulletList(items) =>
      render_bullet_list(
        buf, items, state, allow_lead_list, omit_hoisted_compare_ref,
      )
    @ir.Block::OrderedList(items) => {
      buf.write_string("<ol class=\"ev-list ev-list-ordered\">")
      for item in items {
        buf.write_string("<li>")
        render_inlines(buf, item.inlines, false)
        for child in item.children {
          render_block(
            buf, child, state, allow_lead_list, omit_hoisted_compare_ref,
          )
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
      if is_hoisted_compare(state, cmp) {
        if !omit_hoisted_compare_ref {
          buf.write_string(
            "<p class=\"ev-compare-ref\">Decision comparison matrix is displayed in the Alternatives lens.</p>",
          )
        }
      } else {
        render_compare_block(buf, cmp, -1, state)
      }
    @ir.Block::Tree(tree) => render_tree_block(buf, tree, state)
    @ir.Block::Flow(flow) => render_flow_block(buf, flow, state)
    @ir.Block::Metrics(mb) => render_metrics_block(buf, mb, state)
  }
}
