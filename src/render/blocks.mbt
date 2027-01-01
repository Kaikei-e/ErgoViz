///|
fn span_key(span : @ir.Span) -> String {
  "\{span.line}:\{span.col}"
}

///|
fn is_ref_id_char(ch : Char) -> Bool {
  (ch >= 'a' && ch <= 'z') ||
  (ch >= 'A' && ch <= 'Z') ||
  (ch >= '0' && ch <= '9') ||
  ch == '-' ||
  ch == '_'
}

///|
fn is_safe_ref_id(id : String) -> Bool {
  if id.is_empty() {
    return false
  }
  for ch in id {
    if !is_ref_id_char(ch) {
      return false
    }
  }
  true
}

///|
fn section_anchor_id(section_index : Int32) -> String {
  "ev-s\{section_index}"
}

///|
fn heading_anchor_id(section_index : Int32, h3_ordinal : Int32) -> String {
  "ev-s\{section_index}-h\{h3_ordinal}"
}

///|
fn list_item_anchor_id(
  section_index : Int32,
  block_index : Int32,
  item_index : Int32,
) -> String {
  "ev-s\{section_index}-b\{block_index}-i\{item_index}"
}

///|
fn anchor_ref_id(section_index : Int32, anchor : @outline.AnchorRef) -> String {
  match anchor {
    @outline.AnchorRef::Heading(h) => heading_anchor_id(section_index, h)
    @outline.AnchorRef::ListItem(b, j) =>
      list_item_anchor_id(section_index, b, j)
  }
}

///|
/// Active section anchor numbering context for source-position IDs.
priv struct AnchorContext {
  section_index : Int32
  mut next_h3 : Int32
  mut top_level_block : Int32
}

///|
/// Pre-indexed per-document lookup tables, SVG ID counter, and active section
/// anchor context built once per `render_html` call.
priv struct RenderState {
  mut next_svg_id : Int32
  related_ids : Map[String, Bool]
  literal_ref_set : Map[String, Bool]
  compare_buckets : Map[String, Array[(Int32, @ir.CompareBlock)]]
  emitted_compares : Array[Bool]
  weak_counts : Map[Int32, Int32]
  weak_cell_set : Map[String, Bool]
  uncritical_by_compare : Map[Int32, @ir.UncriticalVerdictSignal]
  mut anchor_ctx : AnchorContext?
}

///|
fn RenderState::new(
  doc : @ir.DocumentIR,
  related_rows : Array[@outline.RelatedRow],
) -> RenderState {
  let related_ids : Map[String, Bool] = Map([])
  for row in related_rows {
    related_ids[row.id] = true
  }
  let literal_ref_set : Map[String, Bool] = Map([])
  for token in doc.literal_refs {
    literal_ref_set[token] = true
  }
  let compare_buckets : Map[String, Array[(Int32, @ir.CompareBlock)]] = Map([])
  for idx, cmp in doc.compares {
    let key = span_key(cmp.span)
    match compare_buckets.get(key) {
      Some(bucket) => bucket.push((idx, cmp))
      None => compare_buckets[key] = [(idx, cmp)]
    }
  }
  let emitted_compares = Array::make(doc.compares.length(), false)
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
    related_ids,
    literal_ref_set,
    compare_buckets,
    emitted_compares,
    weak_counts,
    weak_cell_set,
    uncritical_by_compare,
    anchor_ctx: None,
  }
}

///|
fn RenderState::alloc_svg_id(self : RenderState) -> Int32 {
  let id = self.next_svg_id
  self.next_svg_id += 1
  id
}

///|
fn RenderState::begin_section_anchors(
  self : RenderState,
  section_index : Int32,
) -> Unit {
  self.anchor_ctx = Some({ section_index, next_h3: 1, top_level_block: 0, })
}

///|
fn RenderState::end_section_anchors(self : RenderState) -> Unit {
  self.anchor_ctx = None
}

///|
fn RenderState::set_next_h3(self : RenderState, h3_ord : Int32) -> Unit {
  match self.anchor_ctx {
    Some(ctx) => ctx.next_h3 = h3_ord
    None => ()
  }
}

///|
fn RenderState::set_top_level_block(
  self : RenderState,
  block_index : Int32,
) -> Unit {
  match self.anchor_ctx {
    Some(ctx) => ctx.top_level_block = block_index
    None => ()
  }
}

///|
fn RenderState::top_level_block(self : RenderState) -> Int32 {
  match self.anchor_ctx {
    Some(ctx) => ctx.top_level_block
    None => 0
  }
}

///|
fn RenderState::alloc_h3_anchor_id(self : RenderState) -> String? {
  match self.anchor_ctx {
    Some(ctx) =>
      if ctx.top_level_block > 0 {
        let ordinal = ctx.next_h3
        ctx.next_h3 += 1
        Some(heading_anchor_id(ctx.section_index, ordinal))
      } else {
        None
      }
    None => None
  }
}

///|
fn RenderState::top_level_list_item_anchor_id(
  self : RenderState,
  item_index : Int32,
) -> String? {
  match self.anchor_ctx {
    Some(ctx) =>
      if ctx.top_level_block > 0 {
        Some(
          list_item_anchor_id(
            ctx.section_index,
            ctx.top_level_block,
            item_index,
          ),
        )
      } else {
        None
      }
    None => None
  }
}

///|
/// Matches `cmp` against `doc.compares` by span and structural equality,
/// returning `(compare_index, emit_id)` so each entry gets its ID only once.
fn RenderState::claim_compare(
  self : RenderState,
  cmp : @ir.CompareBlock,
) -> (Int32, Bool) {
  match self.compare_buckets.get(span_key(cmp.span)) {
    Some(bucket) => {
      let mut already_idx : Int32 = -1
      for entry in bucket {
        let (idx, target) = entry
        if target == cmp {
          if !self.emitted_compares[idx] {
            self.emitted_compares[idx] = true
            return (idx, true)
          }
          if already_idx < 0 {
            already_idx = idx
          }
        }
      }
      (already_idx, false)
    }
    None => (-1, false)
  }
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
      @ir.Inline::LabeledAdrRef(id~, label~) => {
        ignore(id)
        if !label.is_empty() {
          return true
        }
      }
    }
  }
  false
}

///|
/// Decides per list whether items qualify for 2-column `.ev-lead-list` layout
/// using `@outline.split_lead`.
fn resolve_lead_list_splits(
  items : Array[@ir.ListItem],
) -> Array[@outline.LeadSplit?]? {
  if items.length() < 2 {
    return None
  }
  let splits : Array[@outline.LeadSplit?] = []
  let mut matched : Int32 = 0
  for item in items {
    match @outline.split_lead(item) {
      Some(split) => {
        if @layout.estimate_text_units(split.key) > 40 {
          return None
        }
        splits.push(Some(split))
        matched += 1
      }
      None => splits.push(None)
    }
  }
  if matched * 2 >= items.length() {
    Some(splits)
  } else {
    None
  }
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
      @ir.Inline::AdrRef(id) => write_escaped_text(buf, id)
      @ir.Inline::LabeledAdrRef(id~, label~) => {
        ignore(id)
        write_escaped_text(buf, label)
      }
    }
  }
}

///|
fn render_inlines(
  buf : StringBuilder,
  inlines : Array[@ir.Inline],
  state : RenderState,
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
        render_inlines(buf, children, state, inside_link)
        buf.write_string("</strong>")
      }
      @ir.Inline::Emphasis(children) => {
        buf.write_string("<em>")
        render_inlines(buf, children, state, inside_link)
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
          render_inlines(buf, text, state, true)
          buf.write_string("</a>")
        } else {
          buf.write_string("<span class=\"ev-blocked-link\">")
          render_inlines_plain_text(buf, text)
          buf.write_string("</span>")
        }
      @ir.Inline::AdrRef(id) => render_adr_ref(buf, id, id, state, inside_link)
      @ir.Inline::LabeledAdrRef(id~, label~) =>
        render_adr_ref(buf, id, label, state, inside_link)
    }
  }
}

///|
fn render_adr_ref(
  buf : StringBuilder,
  id : String,
  label : String,
  state : RenderState,
  inside_link : Bool,
) -> Unit {
  if !inside_link && is_safe_ref_id(id) && state.related_ids.contains(id) {
    buf.write_string("<a class=\"ev-adr-ref\" href=\"#ev-ref-")
    buf.write_string(id)
    buf.write_string("\">")
    write_escaped_text(buf, label)
    buf.write_string("</a>")
  } else {
    buf.write_string("<span class=\"ev-adr-ref\">")
    write_escaped_text(buf, label)
    buf.write_string("</span>")
  }
}

///|
fn has_weak_for_compare(state : RenderState, compare_index : Int32) -> Bool {
  if compare_index < 0 {
    return false
  }
  match state.weak_counts.get(compare_index) {
    Some(count) => count > 0
    None => false
  }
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
  emit_id : Bool,
  state : RenderState,
) -> Unit {
  let verdict_label = compare_verdict_label(cmp)
  let has_weak = has_weak_for_compare(state, compare_index)

  buf.write_string("<figure class=\"ev-compare-figure\"")
  if emit_id && compare_index >= 0 {
    buf.write_string(" id=\"ev-cmp-")
    buf.write_string((compare_index + 1).to_string())
    buf.write_char('"')
  }
  buf.write_string(
    "><div class=\"ev-table-scroll\"><table class=\"ev-compare-table\">",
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
      "<figure class=\"ev-figure ev-tree-figure ev-tree-flat\"><figcaption class=\"ev-figure-caption\">",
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
      "<figure class=\"ev-figure ev-tree-figure ev-tree-compact\"><figcaption class=\"ev-figure-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><div class=\"ev-svg-scroll\">")
    render_compact_tree_svg(buf, tree.title, layout_root, svg_id)
    buf.write_string("</div></figure>")
  } else {
    buf.write_string(
      "<figure class=\"ev-figure ev-tree-figure ev-tree-large\"><figcaption class=\"ev-figure-caption\">",
    )
    write_escaped_text(buf, tree.title)
    buf.write_string("</figcaption><ul class=\"ev-tree-ortho\">")
    render_ortho_tree_nodes(buf, tree.children)
    buf.write_string("</ul></figure>")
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
fn write_li_open(buf : StringBuilder, cls : String, item_id : String?) -> Unit {
  buf.write_string("<li")
  if !cls.is_empty() {
    buf.write_string(" class=\"")
    buf.write_string(cls)
    buf.write_char('"')
  }
  match item_id {
    Some(id) => {
      buf.write_string(" id=\"")
      buf.write_string(id)
      buf.write_char('"')
    }
    None => ()
  }
  buf.write_char('>')
}

///|
fn source_item_number(item_numbers : Array[Int32], idx : Int32) -> Int32 {
  if idx < item_numbers.length() {
    item_numbers[idx]
  } else {
    idx + 1
  }
}

///|
fn render_list_block(
  buf : StringBuilder,
  items : Array[@ir.ListItem],
  item_numbers : Array[Int32],
  state : RenderState,
  ordered : Bool,
  allow_lead_list : Bool,
) -> Unit {
  let saved_top_block = state.top_level_block()
  if allow_lead_list {
    match resolve_lead_list_splits(items) {
      Some(splits) => {
        if ordered {
          buf.write_string(
            "<ol class=\"ev-list ev-list-ordered ev-lead-list\">",
          )
        } else {
          buf.write_string("<ul class=\"ev-list ev-lead-list\">")
        }
        for idx, item in items {
          let item_id = state.top_level_list_item_anchor_id(
            source_item_number(item_numbers, idx),
          )
          let text = match splits[idx] {
            Some(split) => {
              write_li_open(buf, "ev-lead-row", item_id)
              buf.write_string("<div class=\"ev-lead-key\"><strong>")
              render_inlines(buf, split.lead, state, false)
              buf.write_string("</strong></div>")
              split.rest
            }
            None => {
              write_li_open(buf, "ev-lead-row ev-lead-row-plain", item_id)
              item.inlines
            }
          }
          buf.write_string("<div class=\"ev-lead-val\">")
          if has_visible_inlines(text) {
            buf.write_string("<p class=\"ev-paragraph\">")
            render_inlines(buf, text, state, false)
            buf.write_string("</p>")
          }
          state.set_top_level_block(0)
          for child in item.children {
            render_block(buf, child, state, false)
          }
          state.set_top_level_block(saved_top_block)
          buf.write_string("</div></li>")
        }
        if ordered {
          buf.write_string("</ol>")
        } else {
          buf.write_string("</ul>")
        }
        return
      }
      None => ()
    }
  }

  if ordered {
    buf.write_string("<ol class=\"ev-list ev-list-ordered\">")
  } else {
    buf.write_string("<ul class=\"ev-list\">")
  }
  let child_allow_lead = if ordered { allow_lead_list } else { false }
  for idx, item in items {
    let item_id = state.top_level_list_item_anchor_id(
      source_item_number(item_numbers, idx),
    )
    write_li_open(buf, "", item_id)
    render_inlines(buf, item.inlines, state, false)
    state.set_top_level_block(0)
    for child in item.children {
      render_block(buf, child, state, child_allow_lead)
    }
    state.set_top_level_block(saved_top_block)
    buf.write_string("</li>")
  }
  if ordered {
    buf.write_string("</ol>")
  } else {
    buf.write_string("</ul>")
  }
}

///|
fn render_h3_content(
  buf : StringBuilder,
  text : Array[@ir.Inline],
  raw_text : String,
  state : RenderState,
) -> Unit {
  let effective = if text.is_empty() {
    [@ir.Inline::Text(raw_text)]
  } else {
    text
  }
  match @outline.split_leading_ordinal(effective) {
    Some((ordinal, rest)) => {
      buf.write_string("<span class=\"ev-no\">")
      write_escaped_text(buf, ordinal)
      buf.write_string("</span>")
      if !rest.is_empty() {
        buf.write_char(' ')
        render_inlines(buf, rest, state, false)
      }
    }
    None =>
      if text.is_empty() {
        write_escaped_text(buf, raw_text)
      } else {
        render_inlines(buf, text, state, false)
      }
  }
}

///|
fn render_block(
  buf : StringBuilder,
  block : @ir.Block,
  state : RenderState,
  allow_lead_list : Bool,
) -> Unit {
  match block {
    @ir.Block::Heading(level~, text~, raw_text~) => {
      let lvl = clamp_heading_level(level)
      let tag = "h" + lvl.to_string()
      let h3_id = if level == 3 { state.alloc_h3_anchor_id() } else { None }
      buf.write_char('<')
      buf.write_string(tag)
      buf.write_string(" class=\"ev-heading ev-")
      buf.write_string(tag)
      buf.write_char('"')
      match h3_id {
        Some(id) => {
          buf.write_string(" id=\"")
          buf.write_string(id)
          buf.write_char('"')
        }
        None => ()
      }
      buf.write_char('>')
      if level == 3 {
        render_h3_content(buf, text, raw_text, state)
      } else if text.is_empty() {
        write_escaped_text(buf, raw_text)
      } else {
        render_inlines(buf, text, state, false)
      }
      buf.write_string("</")
      buf.write_string(tag)
      buf.write_char('>')
    }
    @ir.Block::Paragraph(inlines) => {
      buf.write_string("<p class=\"ev-paragraph\">")
      render_inlines(buf, inlines, state, false)
      buf.write_string("</p>")
    }
    @ir.Block::BulletList(items) =>
      render_list_block(buf, items, [], state, false, allow_lead_list)
    @ir.Block::OrderedList(items) =>
      render_list_block(buf, items, [], state, true, allow_lead_list)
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
          render_inlines(buf, cell, state, false)
          buf.write_string("</th>")
        }
        buf.write_string("</tr></thead>")
      }
      buf.write_string("<tbody>")
      for row in rows {
        buf.write_string("<tr>")
        for cell in row {
          buf.write_string("<td>")
          render_inlines(buf, cell, state, false)
          buf.write_string("</td>")
        }
        buf.write_string("</tr>")
      }
      buf.write_string("</tbody></table></div>")
    }
    @ir.Block::Compare(cmp) => {
      let (compare_index, emit_id) = state.claim_compare(cmp)
      render_compare_block(buf, cmp, compare_index, emit_id, state)
    }
    @ir.Block::Tree(tree) => render_tree_block(buf, tree, state)
    @ir.Block::Flow(flow) => render_flow_block(buf, flow)
    @ir.Block::Metrics(mb) => render_metrics_block(buf, mb)
  }
}

///|
fn render_source_block(
  buf : StringBuilder,
  sb : @outline.SourceBlock,
  state : RenderState,
  allow_lead_list : Bool,
) -> Unit {
  match sb.block {
    @ir.Block::BulletList(items) =>
      render_list_block(
        buf,
        items,
        sb.item_numbers,
        state,
        false,
        allow_lead_list,
      )
    @ir.Block::OrderedList(items) =>
      render_list_block(
        buf,
        items,
        sb.item_numbers,
        state,
        true,
        allow_lead_list,
      )
    other => render_block(buf, other, state, allow_lead_list)
  }
}
