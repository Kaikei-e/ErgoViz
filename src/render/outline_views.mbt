///|
fn anchor_ref_id(section_index : Int32, anchor : @outline.AnchorRef) -> String {
  match anchor {
    @outline.AnchorRef::Heading(h) => heading_anchor_id(section_index, h)
    @outline.AnchorRef::ListItem(b, j) =>
      list_item_anchor_id(section_index, b, j)
  }
}

///|
priv struct DecisionMapEntry {
  section_index : Int32
  item : @outline.DecisionItem
}

///|
fn collect_decision_map(doc : @ir.DocumentIR) -> Array[DecisionMapEntry] {
  let out : Array[DecisionMapEntry] = []
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Decision {
      let sec_num = idx + 1
      for item in @outline.decision_items(sec.blocks) {
        out.push({ section_index: sec_num, item, })
      }
    }
  }
  out
}

///|
fn count_slot_items(blocks : Array[@ir.Block]) -> Int32 {
  let mut count : Int32 = 0
  for block in blocks {
    match block {
      @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
        count += items.length()
      _ => count += 1
    }
  }
  count
}

///|
fn write_kpi_inner(
  buf : StringBuilder,
  value : Int32,
  label : String,
  sub : String?,
) -> Unit {
  buf.write_string("<span class=\"ev-kpi-value\">")
  buf.write_string(value.to_string())
  buf.write_string("</span><span class=\"ev-kpi-label\">")
  write_escaped_text(buf, label)
  buf.write_string("</span>")
  match sub {
    Some(s) => {
      buf.write_string("<span class=\"ev-kpi-sub\">")
      write_escaped_text(buf, s)
      buf.write_string("</span>")
    }
    None => ()
  }
}

///|
fn write_kpi_lens_tile(
  buf : StringBuilder,
  cls : String,
  target_lens : String?,
  value : Int32,
  label : String,
  sub : String?,
) -> Unit {
  match target_lens {
    Some(for_id) => {
      buf.write_string("<label class=\"")
      buf.write_string(cls)
      buf.write_string("\" for=\"")
      buf.write_string(for_id)
      buf.write_string("\">")
      write_kpi_inner(buf, value, label, sub)
      buf.write_string("</label>")
    }
    None => {
      buf.write_string("<span class=\"")
      buf.write_string(cls)
      buf.write_string("\">")
      write_kpi_inner(buf, value, label, sub)
      buf.write_string("</span>")
    }
  }
}

///|
fn render_kpi_strip(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  dmap_entries : Array[DecisionMapEntry],
  dep_ref_count : Int32,
  has_lens_2 : Bool,
  has_lens_3 : Bool,
  has_lens_4 : Bool,
) -> Unit {
  buf.write_string("<div class=\"ev-kpis\">")

  if !dmap_entries.is_empty() {
    buf.write_string("<a class=\"ev-kpi ev-kpi-decisions\" href=\"#ev-dmap\">")
    write_kpi_inner(buf, dmap_entries.length(), "Decisions", None)
    buf.write_string("</a>")
  }

  if has_section_kind(doc, @ir.SectionKind::Alternatives) {
    let mut opt_count : Int32 = 0
    let mut rejected : Int32 = 0
    let mut adopted : Int32 = 0
    for sec in doc.sections {
      if sec.kind == @ir.SectionKind::Alternatives {
        for opt_list in @outline.option_lists(sec.blocks) {
          for item in opt_list.items {
            opt_count += 1
            match item.verdict {
              @outline.Verdict::Rejected => rejected += 1
              @outline.Verdict::Adopted => adopted += 1
              @outline.Verdict::Unmarked => ()
            }
          }
        }
      }
    }
    let sub = if rejected + adopted > 0 {
      Some("\{rejected} rejected · \{adopted} adopted")
    } else {
      None
    }
    let target = if has_lens_2 { Some("ev-lens-2") } else { None }
    write_kpi_lens_tile(
      buf, "ev-kpi ev-kpi-options", target, opt_count, "Options", sub,
    )
  }

  let gains = count_slot_items(doc.pros)
  let losses = count_slot_items(doc.cons_tradeoffs)
  let risks = count_slot_items(doc.risks)
  let total_tradeoffs = gains + losses + risks
  if total_tradeoffs > 0 {
    let target = if has_lens_3 { Some("ev-lens-3") } else { None }
    write_kpi_lens_tile(
      buf,
      "ev-kpi ev-kpi-tradeoffs",
      target,
      total_tradeoffs,
      "Tradeoffs",
      Some("\{gains} gains · \{losses} losses · \{risks} risks"),
    )
  }

  let total_unknowns = doc.unknown_items.length() + doc.audit.unknown_cell_count
  let unk_cls = if total_unknowns > 0 {
    "ev-kpi ev-kpi-unknowns ev-kpi-alert"
  } else {
    "ev-kpi ev-kpi-unknowns"
  }
  let unk_target = if has_lens_3 { Some("ev-lens-3") } else { None }
  write_kpi_lens_tile(
    buf,
    unk_cls,
    unk_target,
    total_unknowns,
    "Unknowns",
    None,
  )

  if has_section_kind(doc, @ir.SectionKind::Evidence) {
    let mut code_refs : Int32 = 0
    let mut links : Int32 = 0
    for sec in doc.sections {
      if sec.kind == @ir.SectionKind::Evidence {
        let (c, l) = @outline.citation_counts(sec.blocks)
        code_refs += c
        links += l
      }
    }
    let target = if has_lens_4 { Some("ev-lens-4") } else { None }
    write_kpi_lens_tile(
      buf,
      "ev-kpi ev-kpi-evidence",
      target,
      code_refs + links,
      "Evidence",
      Some("\{code_refs} code refs · \{links} links"),
    )
  }

  if dep_ref_count > 0 {
    write_kpi_lens_tile(
      buf,
      "ev-kpi ev-kpi-related",
      Some("ev-lens-5"),
      dep_ref_count,
      "Related",
      None,
    )
  }

  buf.write_string("</div>")
}

///|
fn starts_with_ordinal(plain : String) -> Bool {
  let trimmed = trim_ascii_whitespace(plain)
  let len = trimmed.length()
  let mut i : Int32 = 0
  while i < len {
    let cu = trimmed.code_unit_at(i).to_int()
    if cu >= 0x30 && cu <= 0x39 {
      i += 1
    } else {
      break
    }
  }
  if i == 0 || i >= len {
    return false
  }
  let (cp, _) = next_unicode_scalar(trimmed, i)
  let ch = cp.unsafe_to_char()
  ch == '.' || ch == '．' || ch == ')' || ch == '）'
}

///|
fn render_decision_map(
  buf : StringBuilder,
  entries : Array[DecisionMapEntry],
) -> Unit {
  if entries.is_empty() {
    return
  }
  buf.write_string(
    "<nav class=\"ev-dmap-wrap\" id=\"ev-dmap\" aria-label=\"Decision map\"><h3 class=\"ev-dmap-heading\">Decision map</h3><ol class=\"ev-dmap\">",
  )
  for idx, entry in entries {
    let item = entry.item
    let anchor = anchor_ref_id(entry.section_index, item.anchor)
    buf.write_string(
      "<li class=\"ev-dmap-item\"><a class=\"ev-dmap-card\" href=\"#",
    )
    buf.write_string(anchor)
    buf.write_string("\">")
    if !starts_with_ordinal(item.title) {
      buf.write_string("<span class=\"ev-dmap-no\">")
      buf.write_string((idx + 1).to_string())
      buf.write_string("</span>")
    }
    buf.write_string("<span class=\"ev-dmap-title\">")
    write_escaped_text(buf, item.title)
    buf.write_string(
      "</span><span class=\"ev-dmap-stats\"><span class=\"ev-dmap-stat\">",
    )
    buf.write_string(item.item_count.to_string())
    buf.write_string(" items</span><span class=\"ev-dmap-stat\">")
    buf.write_string(item.refs.length().to_string())
    buf.write_string(" refs</span><span class=\"ev-dmap-stat\">")
    buf.write_string(item.code_count.to_string())
    buf.write_string(" code</span></span>")
    if !item.refs.is_empty() {
      buf.write_string("<span class=\"ev-dmap-refs\">")
      let limit = if item.refs.length() < 6 { item.refs.length() } else { 6 }
      let mut i : Int32 = 0
      while i < limit {
        buf.write_string("<span class=\"ev-dmap-ref\">[[")
        write_escaped_text(buf, item.refs[i])
        buf.write_string("]]</span>")
        i += 1
      }
      if item.refs.length() > 6 {
        buf.write_string("<span class=\"ev-dmap-ref ev-dmap-more\">+")
        buf.write_string((item.refs.length() - 6).to_string())
        buf.write_string("</span>")
      }
      buf.write_string("</span>")
    }
    buf.write_string("</a></li>")
  }
  buf.write_string("</ol></nav>")
}

///|
fn render_option_item(
  buf : StringBuilder,
  item : @outline.OptionItem,
  sec_num : Int32,
  block_num : Int32,
  state : RenderState,
  emit_id : Bool,
) -> Unit {
  let cls = match item.verdict {
    @outline.Verdict::Rejected => "ev-option ev-option-rejected"
    @outline.Verdict::Adopted => "ev-option ev-option-adopted"
    @outline.Verdict::Unmarked => "ev-option ev-option-plain"
  }
  let item_id = if emit_id {
    Some(list_item_anchor_id(sec_num, block_num, item.index))
  } else {
    None
  }
  write_li_open(buf, cls, item_id)
  buf.write_string("<div class=\"ev-option-head\">")
  if !starts_with_ordinal(inlines_plain_string(item.title)) {
    buf.write_string("<span class=\"ev-option-no\">")
    buf.write_string(item.index.to_string())
    buf.write_string("</span>")
  }
  buf.write_string("<span class=\"ev-option-title\">")
  render_inlines(buf, item.title, false)
  buf.write_string("</span>")
  match item.verdict {
    @outline.Verdict::Rejected =>
      buf.write_string(
        "<span class=\"ev-verdict ev-verdict-rejected\"><span class=\"ev-verdict-glyph\" aria-hidden=\"true\">✕</span>Rejected</span>",
      )
    @outline.Verdict::Adopted =>
      buf.write_string(
        "<span class=\"ev-verdict ev-verdict-adopted\"><span class=\"ev-verdict-glyph\" aria-hidden=\"true\">✓</span>Adopted</span>",
      )
    @outline.Verdict::Unmarked => ()
  }
  buf.write_string("</div><div class=\"ev-option-body\">")
  if has_visible_inlines(item.rest) {
    buf.write_string("<p class=\"ev-paragraph\">")
    render_inlines(buf, item.rest, false)
    buf.write_string("</p>")
  }
  let saved_top_block = match state.anchor_ctx {
    Some(ctx) => ctx.top_level_block
    None => 0
  }
  state.set_top_level_block(0)
  for child in item.children {
    render_block(buf, child, state, false, true)
  }
  if !item.sub_options.is_empty() {
    buf.write_string("<ol class=\"ev-options ev-options-sub\">")
    for sub in item.sub_options {
      render_option_item(buf, sub, sec_num, block_num, state, false)
    }
    buf.write_string("</ol>")
  }
  state.set_top_level_block(saved_top_block)
  buf.write_string("</div></li>")
}

///|
fn render_option_list(
  buf : StringBuilder,
  opt_list : @outline.OptionList,
  sec_num : Int32,
  state : RenderState,
) -> Unit {
  let total = opt_list.items.length()
  let mut rejected : Int32 = 0
  let mut adopted : Int32 = 0
  for item in opt_list.items {
    match item.verdict {
      @outline.Verdict::Rejected => rejected += 1
      @outline.Verdict::Adopted => adopted += 1
      @outline.Verdict::Unmarked => ()
    }
  }
  buf.write_string("<p class=\"ev-options-summary\">")
  buf.write_string(total.to_string())
  buf.write_string(" options")
  if rejected + adopted > 0 {
    buf.write_string(" · ")
    buf.write_string(rejected.to_string())
    buf.write_string(" rejected · ")
    buf.write_string(adopted.to_string())
    buf.write_string(" adopted")
  }
  buf.write_string("</p><ol class=\"ev-options\">")
  // OptionList.block_index is 0-based; HTML anchor IDs are 1-based.
  let block_num = opt_list.block_index + 1
  for item in opt_list.items {
    render_option_item(buf, item, sec_num, block_num, state, true)
  }
  buf.write_string("</ol>")
}

///|
fn render_alternatives_section(
  buf : StringBuilder,
  sec : @ir.Section,
  sec_num : Int32,
  state : RenderState,
) -> Unit {
  let opt_lists = @outline.option_lists(sec.blocks)
  if opt_lists.is_empty() {
    render_inline_section_anchored(
      buf,
      sec,
      sec_num,
      state,
      "",
      omit_hoisted_compare_ref=true,
    )
    return
  }
  let by_block : Map[Int32, @outline.OptionList] = Map([])
  for ol in opt_lists {
    by_block[ol.block_index] = ol
  }
  buf.write_string(
    "<article class=\"ev-lens-section\"><h3 class=\"ev-lens-section-heading\" id=\"",
  )
  buf.write_string(section_anchor_id(sec_num))
  buf.write_string("\">")
  write_escaped_text(buf, sec.heading)
  buf.write_string("</h3><div class=\"ev-lens-section-body\">")
  state.begin_section_anchors(sec_num)
  for idx, block in sec.blocks {
    state.set_top_level_block(idx + 1)
    match by_block.get(idx) {
      Some(ol) => render_option_list(buf, ol, sec_num, state)
      None => render_block(buf, block, state, true, true)
    }
  }
  state.end_section_anchors()
  buf.write_string("</div></article>")
}

///|
fn render_evidence_index(
  buf : StringBuilder,
  groups : Array[@outline.EvidenceGroup],
  sec_num : Int32,
) -> Unit {
  if groups.is_empty() {
    return
  }
  buf.write_string(
    "<div class=\"ev-table-scroll\"><table class=\"ev-evidence-index\"><caption>Evidence index</caption><thead><tr><th scope=\"col\">Group</th><th scope=\"col\">Items</th><th scope=\"col\">Code refs</th><th scope=\"col\">Links</th><th scope=\"col\">ADR refs</th></tr></thead><tbody>",
  )
  for g in groups {
    buf.write_string("<tr><th scope=\"row\"><a href=\"#")
    buf.write_string(anchor_ref_id(sec_num, g.anchor))
    buf.write_string("\">")
    write_escaped_text(buf, g.title)
    buf.write_string("</a></th><td>")
    buf.write_string(g.item_count.to_string())
    buf.write_string("</td><td>")
    buf.write_string(g.code_refs.to_string())
    buf.write_string("</td><td>")
    buf.write_string(g.links.to_string())
    buf.write_string("</td><td>")
    buf.write_string(g.adr_refs.to_string())
    buf.write_string("</td></tr>")
  }
  buf.write_string("</tbody></table></div>")
}

///|
fn render_evidence_section(
  buf : StringBuilder,
  sec : @ir.Section,
  sec_num : Int32,
  state : RenderState,
) -> Unit {
  let groups = @outline.evidence_groups(sec.blocks)
  if groups.is_empty() {
    render_inline_section_anchored(buf, sec, sec_num, state, "")
    return
  }
  buf.write_string(
    "<article class=\"ev-lens-section\"><h3 class=\"ev-lens-section-heading\" id=\"",
  )
  buf.write_string(section_anchor_id(sec_num))
  buf.write_string("\">")
  write_escaped_text(buf, sec.heading)
  buf.write_string("</h3><div class=\"ev-lens-section-body\">")
  render_evidence_index(buf, groups, sec_num)
  render_section_blocks_with_anchors(
    buf,
    sec.blocks,
    sec_num,
    state,
    true,
    false,
  )
  buf.write_string("</div></article>")
}

///|
fn build_frontmatter_edge_roles(doc : @ir.DocumentIR) -> Map[String, String] {
  let roles : Map[String, String] = Map([])
  for id in doc.frontmatter.supersedes {
    upsert_dep_ref(roles, id, "supersedes")
  }
  for id in doc.frontmatter.depends_on {
    upsert_dep_ref(roles, id, "depends-on")
  }
  roles
}

///|
fn related_edge_kind(
  ids : Array[String],
  edge_roles : Map[String, String],
) -> String {
  if ids.is_empty() {
    return "ref"
  }
  match edge_roles.get(ids[0]) {
    Some(role) => role
    None => "ref"
  }
}

///|
fn render_related_table(
  buf : StringBuilder,
  rt : @outline.RefTable,
  raw_items : Array[@ir.ListItem],
  sec_num : Int32,
  edge_roles : Map[String, String],
  state : RenderState,
) -> Unit {
  let saved_top_block = match state.anchor_ctx {
    Some(ctx) => ctx.top_level_block
    None => 0
  }
  state.set_top_level_block(0)
  buf.write_string(
    "<div class=\"ev-table-scroll\"><table class=\"ev-ref-table\"><caption>Related ADRs</caption><thead><tr><th scope=\"col\">ADR</th><th scope=\"col\">Edge</th><th scope=\"col\">Description</th></tr></thead><tbody>",
  )
  for row in rt.rows {
    buf.write_string("<tr id=\"")
    buf.write_string(anchor_ref_id(sec_num, row.anchor))
    buf.write_string("\"><th scope=\"row\">")
    for i, id in row.ids {
      if i > 0 {
        buf.write_char(' ')
      }
      buf.write_string("<span class=\"ev-adr-ref\">[[")
      write_escaped_text(buf, id)
      buf.write_string("]]</span>")
    }
    let edge = related_edge_kind(row.ids, edge_roles)
    buf.write_string("</th><td><span class=\"ev-edge ev-edge-")
    buf.write_string(edge)
    buf.write_string("\">")
    buf.write_string(edge)
    buf.write_string("</span></td><td>")
    if !row.qualifier.is_empty() {
      buf.write_char('(')
      write_escaped_text(buf, row.qualifier)
      buf.write_char(')')
      if has_visible_inlines(row.description) {
        buf.write_char(' ')
      }
    }
    render_inlines(buf, row.description, false)
    match row.anchor {
      @outline.AnchorRef::ListItem(_, item_idx) =>
        if item_idx >= 1 && item_idx <= raw_items.length() {
          for child in raw_items[item_idx - 1].children {
            render_block(buf, child, state, false, false)
          }
        }
      _ => ()
    }
    buf.write_string("</td></tr>")
  }
  buf.write_string("</tbody></table></div>")
  if !rt.leftovers.is_empty() {
    buf.write_string("<ul class=\"ev-list\">")
    for item_idx in rt.leftovers {
      if item_idx >= 1 && item_idx <= raw_items.length() {
        let item = raw_items[item_idx - 1]
        buf.write_string("<li>")
        render_inlines(buf, item.inlines, false)
        for child in item.children {
          render_block(buf, child, state, false, false)
        }
        buf.write_string("</li>")
      }
    }
    buf.write_string("</ul>")
  }
  state.set_top_level_block(saved_top_block)
}

///|
fn render_related_section(
  buf : StringBuilder,
  sec : @ir.Section,
  sec_num : Int32,
  edge_roles : Map[String, String],
  state : RenderState,
) -> Unit {
  let rt = match @outline.ref_table(sec.blocks) {
    Some(t) => t
    None => {
      render_inline_section_anchored(buf, sec, sec_num, state, "")
      return
    }
  }
  buf.write_string(
    "<article class=\"ev-lens-section\"><h3 class=\"ev-lens-section-heading\" id=\"",
  )
  buf.write_string(section_anchor_id(sec_num))
  buf.write_string("\">")
  write_escaped_text(buf, sec.heading)
  buf.write_string("</h3><div class=\"ev-lens-section-body\">")
  state.begin_section_anchors(sec_num)
  for idx, block in sec.blocks {
    state.set_top_level_block(idx + 1)
    if idx == rt.block_index {
      match block {
        @ir.Block::BulletList(items) | @ir.Block::OrderedList(items) =>
          render_related_table(buf, rt, items, sec_num, edge_roles, state)
        _ => render_block(buf, block, state, true, false)
      }
    } else {
      render_block(buf, block, state, true, false)
    }
  }
  state.end_section_anchors()
  buf.write_string("</div></article>")
}
