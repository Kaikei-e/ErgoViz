///|
priv struct PartH3 {
  anchor_id : String
  inlines : Array[@ir.Inline]
  raw_text : String
}

///|
fn collect_part_h3s(
  blocks : Array[@ir.Block],
  part : @outline.DocPart,
) -> Array[PartH3] {
  let out : Array[PartH3] = []
  for range in part.ranges {
    let mut h3_ord = range.first_h3
    let mut i = range.start
    while i < range.end {
      match blocks[i] {
        @ir.Block::Heading(level~, text~, raw_text~) if level == 3 => {
          out.push({
            anchor_id: heading_anchor_id(part.section_index, h3_ord),
            inlines: text,
            raw_text,
          })
          h3_ord += 1
        }
        _ => ()
      }
      i += 1
    }
  }
  out
}

///|
fn section_kind_modifier(kind : @ir.SectionKind) -> String {
  match kind {
    @ir.SectionKind::Decision => "decision"
    @ir.SectionKind::Alternatives => "alternatives"
    @ir.SectionKind::Consequences => "consequences"
    @ir.SectionKind::Context => "context"
    @ir.SectionKind::Evidence => "evidence"
    @ir.SectionKind::Other(_) => "other"
    @ir.SectionKind::Status => "status"
    @ir.SectionKind::Related => "related"
  }
}

///|
fn write_section_open(
  buf : StringBuilder,
  part : @outline.DocPart,
  state : RenderState,
) -> Unit {
  buf.write_string("<section class=\"ev-section ev-section-")
  buf.write_string(section_kind_modifier(part.kind))
  buf.write_string("\"><h2 class=\"ev-section-title\" id=\"")
  buf.write_string(part_anchor_id(part))
  buf.write_string("\">")
  if part.heading.is_empty() {
    write_escaped_text(buf, part.heading_text)
  } else {
    render_inlines(buf, part.heading, state, false)
  }
  buf.write_string("</h2>")
}

///|
fn render_decision_clauses(buf : StringBuilder, h3s : Array[PartH3]) -> Unit {
  let parsed : Array[(String, (String, Array[@ir.Inline])?, Array[@ir.Inline])] = []
  let mut any_ordinal = false
  for h in h3s {
    let effective = if h.inlines.is_empty() {
      [@ir.Inline::Text(h.raw_text)]
    } else {
      h.inlines
    }
    let split = @outline.split_leading_ordinal(effective)
    if split is Some(_) {
      any_ordinal = true
    }
    parsed.push((h.anchor_id, split, effective))
  }
  if any_ordinal {
    buf.write_string("<ol class=\"ev-clauses\">")
  } else {
    buf.write_string("<ol class=\"ev-clauses ev-clauses-plain\">")
  }
  for entry in parsed {
    let (anchor_id, split, effective) = entry
    buf.write_string("<li class=\"ev-clause\"><a href=\"#")
    buf.write_string(anchor_id)
    buf.write_string("\">")
    if any_ordinal {
      match split {
        Some((ord, rest)) => {
          buf.write_string("<span class=\"ev-no\">")
          write_escaped_text(buf, ord)
          buf.write_string("</span><span>")
          render_inlines_plain_text(buf, rest)
          buf.write_string("</span>")
        }
        None => {
          buf.write_string("<span class=\"ev-no\"></span><span>")
          render_inlines_plain_text(buf, effective)
          buf.write_string("</span>")
        }
      }
    } else {
      buf.write_string("<span>")
      render_inlines_plain_text(buf, effective)
      buf.write_string("</span>")
    }
    buf.write_string("</a></li>")
  }
  buf.write_string("</ol>")
}

///|
fn render_decision_part(
  buf : StringBuilder,
  sec : @ir.Section,
  part : @outline.DocPart,
  state : RenderState,
) -> Unit {
  write_section_open(buf, part, state)
  let h3s = collect_part_h3s(sec.blocks, part)
  let need_clauses = h3s.length() >= 2
  let mut is_first_block = true
  let mut emitted_clauses = false
  state.begin_section_anchors(part.section_index)
  for range in part.ranges {
    state.set_next_h3(range.first_h3)
    let mut i = range.start
    while i < range.end {
      let block = sec.blocks[i]
      state.set_top_level_block(i + 1)
      if is_first_block {
        is_first_block = false
        match block {
          @ir.Block::Paragraph(inlines) => {
            buf.write_string("<p class=\"ev-paragraph ev-lede\">")
            render_inlines(buf, inlines, state, false)
            buf.write_string("</p>")
            i += 1
            continue
          }
          _ => ()
        }
      }
      if need_clauses && !emitted_clauses {
        match block {
          @ir.Block::Heading(level~, ..) if level == 3 => {
            render_decision_clauses(buf, h3s)
            emitted_clauses = true
          }
          _ => ()
        }
      }
      render_block(buf, block, state, true)
      i += 1
    }
  }
  state.end_section_anchors()
  buf.write_string("</section>")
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
  buf.write_string("<div class=\"ev-option-title\">")
  render_inlines(buf, item.title, state, false)
  match item.verdict {
    @outline.Verdict::Rejected =>
      buf.write_string(
        "<span class=\"ev-verdict\"><span aria-hidden=\"true\">✕</span> Rejected</span>",
      )
    @outline.Verdict::Adopted =>
      buf.write_string(
        "<span class=\"ev-verdict\"><span aria-hidden=\"true\">✓</span> Adopted</span>",
      )
    @outline.Verdict::Unmarked => ()
  }
  buf.write_string("</div><div class=\"ev-option-body\">")
  if has_visible_inlines(item.rest) {
    buf.write_string("<p class=\"ev-paragraph\">")
    render_inlines(buf, item.rest, state, false)
    buf.write_string("</p>")
  }
  let saved_top_block = state.top_level_block()
  state.set_top_level_block(0)
  for child in item.children {
    render_block(buf, child, state, false)
  }
  if !item.sub_options.is_empty() {
    buf.write_string("<ul class=\"ev-options ev-options-sub\">")
    for sub in item.sub_options {
      render_option_item(buf, sub, sec_num, block_num, state, false)
    }
    buf.write_string("</ul>")
  }
  state.set_top_level_block(saved_top_block)
  buf.write_string("</div></li>")
}

///|
fn render_option_list(
  buf : StringBuilder,
  opt_list : @outline.OptionList,
  sec_num : Int32,
  src_block_num : Int32,
  state : RenderState,
) -> Unit {
  if opt_list.ordered {
    buf.write_string("<ol class=\"ev-options\">")
  } else {
    buf.write_string("<ul class=\"ev-options\">")
  }
  for item in opt_list.items {
    render_option_item(buf, item, sec_num, src_block_num, state, true)
  }
  if opt_list.ordered {
    buf.write_string("</ol>")
  } else {
    buf.write_string("</ul>")
  }
}

///|
fn render_alternatives_part(
  buf : StringBuilder,
  sec : @ir.Section,
  part : @outline.DocPart,
  state : RenderState,
) -> Unit {
  write_section_open(buf, part, state)
  state.begin_section_anchors(part.section_index)
  for range in part.ranges {
    let slice : Array[@ir.Block] = []
    let mut k = range.start
    while k < range.end {
      slice.push(sec.blocks[k])
      k += 1
    }
    let by_block : Map[Int32, @outline.OptionList] = Map([])
    for ol in @outline.option_lists(slice) {
      by_block[range.start + ol.block_index] = ol
    }
    state.set_next_h3(range.first_h3)
    let mut i = range.start
    while i < range.end {
      state.set_top_level_block(i + 1)
      match by_block.get(i) {
        Some(ol) =>
          render_option_list(buf, ol, part.section_index, i + 1, state)
        None => render_block(buf, sec.blocks[i], state, true)
      }
      i += 1
    }
  }
  state.end_section_anchors()
  buf.write_string("</section>")
}

///|
fn slot_entry_class(kind : @outline.SlotKind) -> String {
  match kind {
    @outline.SlotKind::Pros => "ev-entry-gain"
    @outline.SlotKind::ConsTradeoffs => "ev-entry-loss"
    @outline.SlotKind::Risks => "ev-entry-risk"
    @outline.SlotKind::Unknowns => "ev-entry-unknown"
    @outline.SlotKind::RevisitThreshold => "ev-entry-revisit"
  }
}

///|
fn render_ledger_entry(
  buf : StringBuilder,
  entry : @outline.LedgerEntry,
  sec_num : Int32,
  state : RenderState,
) -> Unit {
  buf.write_string("<div class=\"ev-entry ")
  buf.write_string(slot_entry_class(entry.kind))
  buf.write_string("\" id=\"")
  buf.write_string(anchor_ref_id(sec_num, entry.anchor))
  buf.write_string("\"><h3 class=\"ev-entry-title\">")
  render_inlines(buf, entry.title, state, false)
  buf.write_string("</h3>")
  if has_visible_inlines(entry.lead_rest) {
    buf.write_string("<ul class=\"ev-list\"><li>")
    render_inlines(buf, entry.lead_rest, state, false)
    buf.write_string("</li></ul>")
  }
  for sb in entry.body {
    state.set_top_level_block(sb.index + 1)
    render_source_block(buf, sb, state, false)
  }
  if !entry.children.is_empty() {
    state.set_top_level_block(0)
    for child in entry.children {
      render_block(buf, child, state, false)
    }
  }
  buf.write_string("</div>")
}

///|
fn render_consequences_part(
  buf : StringBuilder,
  sec : @ir.Section,
  part : @outline.DocPart,
  state : RenderState,
) -> Unit {
  write_section_open(buf, part, state)
  if part.ranges.is_empty() {
    buf.write_string("</section>")
    return
  }
  // Map every top-level H3 to its 1-based source ordinal so flow headings after
  // classified H3 ledger entries preserve their original anchor numbers.
  let h3_ordinals = Array::make(sec.blocks.length(), 0)
  let mut h3_ord : Int32 = 0
  for idx, block in sec.blocks {
    match block {
      @ir.Block::Heading(level~, ..) if level == 3 => {
        h3_ord += 1
        h3_ordinals[idx] = h3_ord
      }
      _ => ()
    }
  }
  state.begin_section_anchors(part.section_index)
  for cp in @outline.consequence_parts(sec.blocks) {
    match cp {
      @outline.ConsequencePart::Ledger(entries) => {
        buf.write_string("<div class=\"ev-ledger\">")
        for entry in entries {
          render_ledger_entry(buf, entry, part.section_index, state)
        }
        buf.write_string("</div>")
      }
      @outline.ConsequencePart::Flow(sb) => {
        state.set_top_level_block(sb.index + 1)
        if h3_ordinals[sb.index] > 0 {
          state.set_next_h3(h3_ordinals[sb.index])
        }
        render_source_block(buf, sb, state, true)
      }
    }
  }
  state.end_section_anchors()
  buf.write_string("</section>")
}

///|
fn relation_word(rel : @outline.Relation) -> String {
  match rel {
    @outline.Relation::Supersedes => "supersedes"
    @outline.Relation::DependsOn => "depends-on"
    @outline.Relation::Mentioned => "mentioned"
  }
}

///|
fn render_related_rows_table(
  buf : StringBuilder,
  rows : Array[@outline.RelatedRow],
  state : RenderState,
) -> Unit {
  if rows.is_empty() {
    return
  }
  let mut has_desc = false
  for row in rows {
    if !row.qualifier.is_empty() ||
      has_visible_inlines(row.description) ||
      !row.children.is_empty() {
      has_desc = true
      break
    }
  }
  buf.write_string(
    "<div class=\"ev-table-scroll\"><table class=\"ev-ref-table\"><thead><tr><th scope=\"col\">ADR</th><th scope=\"col\">Relation</th>",
  )
  if has_desc {
    buf.write_string("<th scope=\"col\">Description</th>")
  }
  buf.write_string("</tr></thead><tbody>")
  let saved_top_block = state.top_level_block()
  state.set_top_level_block(0)
  for row in rows {
    if is_safe_ref_id(row.id) {
      buf.write_string("<tr id=\"ev-ref-")
      buf.write_string(row.id)
      buf.write_string("\"><th scope=\"row\">")
    } else {
      buf.write_string("<tr><th scope=\"row\">")
    }
    write_escaped_text(buf, row.id)
    buf.write_string("</th><td>")
    buf.write_string(relation_word(row.relation))
    buf.write_string("</td>")
    if has_desc {
      buf.write_string("<td>")
      if !row.qualifier.is_empty() {
        buf.write_char('(')
        write_escaped_text(buf, row.qualifier)
        buf.write_char(')')
        if has_visible_inlines(row.description) {
          buf.write_char(' ')
        }
      }
      render_inlines(buf, row.description, state, false)
      for child in row.children {
        render_block(buf, child, state, false)
      }
      buf.write_string("</td>")
    }
    buf.write_string("</tr>")
  }
  state.set_top_level_block(saved_top_block)
  buf.write_string("</tbody></table></div>")
}

///|
fn render_related_leftovers(
  buf : StringBuilder,
  block : @ir.Block,
  leftovers : Array[Int32],
  state : RenderState,
) -> Unit {
  if leftovers.is_empty() {
    return
  }
  let (ordered, raw_items) = match block {
    @ir.Block::BulletList(items) => (false, items)
    @ir.Block::OrderedList(items) => (true, items)
    _ => return
  }
  let kept : Array[@ir.ListItem] = []
  for item_ord in leftovers {
    if item_ord >= 1 && item_ord <= raw_items.length() {
      kept.push(raw_items[item_ord - 1])
    }
  }
  if !kept.is_empty() {
    let saved_top_block = state.top_level_block()
    state.set_top_level_block(0)
    render_list_block(buf, kept, [], state, ordered, false)
    state.set_top_level_block(saved_top_block)
  }
}

///|
fn render_related_part(
  buf : StringBuilder,
  sec : @ir.Section,
  part : @outline.DocPart,
  related_rows : Array[@outline.RelatedRow],
  is_first_related : Bool,
  state : RenderState,
) -> Unit {
  write_section_open(buf, part, state)
  if is_first_related {
    render_related_rows_table(buf, related_rows, state)
  }
  let rt = @outline.ref_table(sec.blocks)
  state.begin_section_anchors(part.section_index)
  for range in part.ranges {
    state.set_next_h3(range.first_h3)
    let mut i = range.start
    while i < range.end {
      state.set_top_level_block(i + 1)
      match rt {
        Some(tbl) if i == tbl.block_index =>
          render_related_leftovers(buf, sec.blocks[i], tbl.leftovers, state)
        _ => render_block(buf, sec.blocks[i], state, true)
      }
      i += 1
    }
  }
  state.end_section_anchors()
  buf.write_string("</section>")
}

///|
fn render_generated_related_section(
  buf : StringBuilder,
  related_rows : Array[@outline.RelatedRow],
  state : RenderState,
) -> Unit {
  buf.write_string(
    "<section class=\"ev-section ev-section-related\"><h2 class=\"ev-section-title\" id=\"ev-related\">Related ADRs</h2>",
  )
  render_related_rows_table(buf, related_rows, state)
  buf.write_string("</section>")
}

///|
fn render_ordinary_part(
  buf : StringBuilder,
  sec : @ir.Section,
  part : @outline.DocPart,
  state : RenderState,
) -> Unit {
  write_section_open(buf, part, state)
  state.begin_section_anchors(part.section_index)
  for range in part.ranges {
    state.set_next_h3(range.first_h3)
    let mut i = range.start
    while i < range.end {
      state.set_top_level_block(i + 1)
      render_block(buf, sec.blocks[i], state, true)
      i += 1
    }
  }
  state.end_section_anchors()
  buf.write_string("</section>")
}

///|
fn render_sections(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  parts : Array[@outline.DocPart],
  related_rows : Array[@outline.RelatedRow],
  has_generated_related : Bool,
  state : RenderState,
) -> Unit {
  let mut emitted_related_table = false
  for part in parts {
    let sec = doc.sections[part.section_index - 1]
    match part.kind {
      @ir.SectionKind::Decision => render_decision_part(buf, sec, part, state)
      @ir.SectionKind::Alternatives =>
        render_alternatives_part(buf, sec, part, state)
      @ir.SectionKind::Consequences =>
        render_consequences_part(buf, sec, part, state)
      @ir.SectionKind::Related => {
        let is_first = !emitted_related_table
        emitted_related_table = true
        render_related_part(buf, sec, part, related_rows, is_first, state)
      }
      @ir.SectionKind::Context
      | @ir.SectionKind::Evidence
      | @ir.SectionKind::Other(_)
      | @ir.SectionKind::Status => render_ordinary_part(buf, sec, part, state)
    }
  }
  if has_generated_related {
    render_generated_related_section(buf, related_rows, state)
  }
}

///|
fn render_other_frontmatter(
  buf : StringBuilder,
  extra_fields : Array[@ir.ExtraField],
) -> Unit {
  if extra_fields.is_empty() {
    return
  }
  buf.write_string(
    "<section class=\"ev-section\"><h2 class=\"ev-section-title\" id=\"ev-other-frontmatter\">Other frontmatter</h2><ul class=\"ev-list ev-lead-list\">",
  )
  for field in extra_fields {
    buf.write_string(
      "<li class=\"ev-lead-row\"><div class=\"ev-lead-key\"><strong>",
    )
    write_escaped_text(buf, field.key)
    buf.write_string("</strong></div><div class=\"ev-lead-val\">")
    match field.value {
      @ir.ExtraValue::Scalar(s) =>
        if !s.is_empty() {
          buf.write_string("<p class=\"ev-paragraph\">")
          write_escaped_text(buf, s)
          buf.write_string("</p>")
        }
      @ir.ExtraValue::Items(items) =>
        if !items.is_empty() {
          buf.write_string("<p class=\"ev-paragraph\">")
          for i, item in items {
            if i > 0 {
              buf.write_string(", ")
            }
            buf.write_string("<code class=\"ev-inline-code\">")
            write_escaped_text(buf, item)
            buf.write_string("</code>")
          }
          buf.write_string("</p>")
        }
      @ir.ExtraValue::Raw(s) => {
        buf.write_string("<pre class=\"ev-code-block\"><code>")
        write_escaped_text(buf, s)
        buf.write_string("</code></pre>")
      }
    }
    buf.write_string("</div></li>")
  }
  buf.write_string("</ul></section>")
}

///|
fn render_footer(buf : StringBuilder, tags : Array[String]) -> Unit {
  if tags.is_empty() {
    return
  }
  buf.write_string("<footer class=\"ev-foot\">Tags: ")
  for i, tag in tags {
    if i > 0 {
      buf.write_string(", ")
    }
    write_escaped_text(buf, tag)
  }
  buf.write_string("</footer>")
}
