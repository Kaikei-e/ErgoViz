///|
fn effect_class_and_note(status : @ir.AdrStatus) -> (String, String?) {
  match @outline.effect_of(status) {
    @outline.Effect::Binding => ("ev-is-accepted", Some("Binding"))
    @outline.Effect::Pending => ("ev-is-proposed", Some("Not binding yet"))
    @outline.Effect::Inactive => ("ev-is-inactive", Some("Not binding"))
    @outline.Effect::Unstated => ("ev-is-other", None)
  }
}

///|
fn title_size_class(title : String) -> String {
  match @layout.title_step(title) {
    1 => "ev-title-xl"
    2 => "ev-title-l"
    3 => "ev-title-m"
    _ => "ev-title-s"
  }
}

///|
fn render_header_node(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state_note : String?,
) -> Unit {
  let fm = doc.frontmatter
  buf.write_string(
    "<div class=\"ev-node\"><p class=\"ev-state\"><strong class=\"ev-state-word\">",
  )
  write_escaped_text(buf, fm.status.as_str())
  buf.write_string("</strong>")
  match state_note {
    Some(note) => {
      buf.write_string("<span class=\"ev-state-note\">")
      write_escaped_text(buf, note)
      buf.write_string("</span>")
    }
    None => ()
  }
  buf.write_string("</p><h1 class=\"ev-title ")
  buf.write_string(title_size_class(fm.title))
  buf.write_string("\">")
  write_escaped_text(buf, fm.title)
  buf.write_string("</h1>")

  let choice_limit = if doc.compares.length() < 3 {
    doc.compares.length()
  } else {
    3
  }
  for i = 0; i < choice_limit; i = i + 1 {
    buf.write_string("<p class=\"ev-choice\">Recommended: <a href=\"#ev-cmp-")
    buf.write_string((i + 1).to_string())
    buf.write_string("\">")
    write_escaped_text(buf, compare_verdict_label(doc.compares[i]))
    buf.write_string("</a></p>")
  }

  buf.write_string("<p class=\"ev-record\">")
  match @outline.adr_id_from_h1(doc.doc_title_h1) {
    Some(adr_id) => {
      buf.write_string("<span class=\"ev-id\">")
      write_escaped_text(buf, adr_id)
      buf.write_string("</span>")
    }
    None => ()
  }
  buf.write_string("<time datetime=\"")
  write_escaped_attr(buf, fm.date)
  buf.write_string("\">")
  write_escaped_text(buf, fm.date)
  buf.write_string("</time>")
  if !fm.affected_components.is_empty() {
    buf.write_string("<span class=\"ev-components\">")
    for i, comp in fm.affected_components {
      if i > 0 {
        buf.write_string(", ")
      }
      write_escaped_text(buf, comp)
    }
    buf.write_string("</span>")
  }
  buf.write_string("</p></div>")
}

///|
fn render_edge_list(
  buf : StringBuilder,
  ids : Array[String],
  state : RenderState,
) -> Unit {
  buf.write_string("<ul class=\"ev-edge-list\">")
  for id in ids {
    if is_safe_ref_id(id) && state.related_ids.contains(id) {
      buf.write_string("<li><a class=\"ev-edge-id\" href=\"#ev-ref-")
      buf.write_string(id)
      buf.write_string("\">")
      write_escaped_text(buf, id)
      buf.write_string("</a></li>")
    } else {
      buf.write_string("<li><span class=\"ev-edge-id\">")
      write_escaped_text(buf, id)
      buf.write_string("</span></li>")
    }
  }
  buf.write_string("</ul>")
}

///|
fn render_edge_group(
  buf : StringBuilder,
  edge_cls : String,
  label : String,
  ids : Array[String],
  expand_all : Bool,
  state : RenderState,
) -> Unit {
  if ids.is_empty() {
    return
  }
  buf.write_string("<div class=\"ev-edge ")
  buf.write_string(edge_cls)
  buf.write_string("\">")
  if ids.length() >= 7 {
    if expand_all {
      buf.write_string(
        "<details class=\"ev-meta-more\" open><summary class=\"ev-edge-label\">",
      )
    } else {
      buf.write_string(
        "<details class=\"ev-meta-more\"><summary class=\"ev-edge-label\">",
      )
    }
    write_escaped_text(buf, label)
    buf.write_string(" (")
    buf.write_string(ids.length().to_string())
    buf.write_string(")</summary>")
    render_edge_list(buf, ids, state)
    buf.write_string("</details>")
  } else {
    buf.write_string("<p class=\"ev-edge-label\">")
    write_escaped_text(buf, label)
    buf.write_string("</p>")
    render_edge_list(buf, ids, state)
  }
  buf.write_string("</div>")
}

///|
fn render_header_incoming(
  buf : StringBuilder,
  fm : @ir.Frontmatter,
  expand_all : Bool,
  state : RenderState,
) -> Unit {
  if fm.supersedes.is_empty() && fm.depends_on.is_empty() {
    return
  }
  buf.write_string("<div class=\"ev-in\">")
  render_edge_group(
    buf,
    "ev-edge-supersedes",
    "Supersedes",
    fm.supersedes,
    expand_all,
    state,
  )
  render_edge_group(
    buf,
    "ev-edge-depends",
    "Depends on",
    fm.depends_on,
    expand_all,
    state,
  )
  buf.write_string("</div>")
}

///|
fn locate_href(doc : @ir.DocumentIR, text : String) -> String? {
  match @outline.locate_text(doc.sections, text) {
    Some(loc) =>
      match loc.anchor {
        Some(anchor) => Some("#" + anchor_ref_id(loc.section_index, anchor))
        None => Some("#" + section_anchor_id(loc.section_index))
      }
    None => None
  }
}

///|
fn consequences_section_href(doc : @ir.DocumentIR) -> String? {
  for idx, sec in doc.sections {
    if sec.kind == @ir.SectionKind::Consequences {
      return Some("#" + section_anchor_id(idx + 1))
    }
  }
  None
}

///|
fn compare_href(doc : @ir.DocumentIR, compare_index : Int32) -> String? {
  if compare_index >= 0 && compare_index < doc.compares.length() {
    Some("#ev-cmp-\{compare_index + 1}")
  } else {
    None
  }
}

///|
fn first_unknown_compare_href(doc : @ir.DocumentIR) -> String? {
  for cmp_idx, cmp in doc.compares {
    for crit in cmp.criteria {
      for rating in crit.ratings {
        if rating == @ir.CompareRating::Unknown {
          return Some("#ev-cmp-\{cmp_idx + 1}")
        }
      }
    }
  }
  None
}

///|
/// Shows `[[000042]]` as `000042`, matching how references appear in the body.
fn unbracket_refs(text : String, state : RenderState) -> String {
  let chars = text.to_array()
  let buf = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '[' && i + 1 < chars.length() && chars[i + 1] == '[' {
      let id = StringBuilder()
      let mut j = i + 2
      while j < chars.length() && is_ref_id_char(chars[j]) {
        id.write_char(chars[j])
        j += 1
      }
      if !id.is_empty() &&
        j + 1 < chars.length() &&
        chars[j] == ']' &&
        chars[j + 1] == ']' {
        let token = "[[\{id}]]"
        if state.literal_ref_set.contains(token) {
          buf.write_string(token)
        } else {
          buf.write_string(id.to_string())
        }
        i = j + 2
        continue
      }
    }
    buf.write_char(chars[i])
    i += 1
  }
  buf.to_string()
}

///|
fn write_open_item(
  buf : StringBuilder,
  href : String?,
  text : String,
  state : RenderState,
) -> Unit {
  match href {
    Some(h) => {
      buf.write_string("<li><a class=\"ev-open-link\" href=\"")
      buf.write_string(h)
      buf.write_string("\"><span class=\"ev-open-text\">")
      write_escaped_text(buf, unbracket_refs(text, state))
      buf.write_string("</span></a></li>")
    }
    None => {
      buf.write_string(
        "<li><span class=\"ev-open-link\"><span class=\"ev-open-text\">",
      )
      write_escaped_text(buf, unbracket_refs(text, state))
      buf.write_string("</span></span></li>")
    }
  }
}

///|
fn write_open_more(
  buf : StringBuilder,
  href : String?,
  remaining : Int32,
) -> Unit {
  match href {
    Some(h) => {
      buf.write_string("<li><a class=\"ev-open-link ev-open-more\" href=\"")
      buf.write_string(h)
      buf.write_string("\">")
      buf.write_string(remaining.to_string())
      buf.write_string(" more</a></li>")
    }
    None => {
      buf.write_string("<li><span class=\"ev-open-link ev-open-more\">")
      buf.write_string(remaining.to_string())
      buf.write_string(" more</span></li>")
    }
  }
}

///|
fn resolve_more_href(
  doc : @ir.DocumentIR,
  fourth_text : String,
  first_located : String?,
) -> String? {
  match locate_href(doc, fourth_text) {
    Some(h) => Some(h)
    None =>
      match first_located {
        Some(h) => Some(h)
        None => consequences_section_href(doc)
      }
  }
}

///|
fn render_open_revisit(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let items = @outline.slot_item_texts(doc.revisit_thresholds)
  if items.is_empty() {
    return
  }
  buf.write_string(
    "<div class=\"ev-open ev-open-revisit\"><p class=\"ev-open-title\"><span>Revisit if</span></p><ul class=\"ev-open-list\">",
  )
  let limit = if items.length() < 3 { items.length() } else { 3 }
  let mut first_located : String? = None
  for i = 0; i < limit; i = i + 1 {
    let href = locate_href(doc, items[i])
    if first_located is None {
      first_located = href
    }
    write_open_item(buf, href, items[i], state)
  }
  if items.length() > 3 {
    let more_href = resolve_more_href(doc, items[3], first_located)
    write_open_more(buf, more_href, items.length() - 3)
  }
  buf.write_string("</ul></div>")
}

///|
fn render_open_weak(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let weak_items : Array[@ir.WeakCellSignal] = []
  for sig in doc.audit.weak_cells {
    if sig.reason != "unknown_rating" {
      weak_items.push(sig)
    }
  }
  let mut uncritical_href : String? = None
  for sig in doc.audit.uncritical_verdicts {
    if !has_weak_for_compare(state, sig.compare_index) {
      match compare_href(doc, sig.compare_index) {
        Some(h) => {
          uncritical_href = Some(h)
          break
        }
        None => ()
      }
    }
  }
  if weak_items.is_empty() && uncritical_href is None {
    return
  }
  if weak_items.is_empty() {
    buf.write_string(
      "<div class=\"ev-open ev-open-weak\"><p class=\"ev-open-title\"><span>No tradeoffs recorded</span></p><ul class=\"ev-open-list\">",
    )
    write_open_item(
      buf, uncritical_href, "Every criterion rates the recommended option highest",
      state,
    )
    buf.write_string("</ul></div>")
    return
  }

  buf.write_string(
    "<div class=\"ev-open ev-open-weak\"><p class=\"ev-open-title\"><span>Weak ratings</span><span class=\"ev-open-count\">",
  )
  buf.write_string(weak_items.length().to_string())
  buf.write_string("</span></p><ul class=\"ev-open-list\">")
  let limit = if weak_items.length() < 3 { weak_items.length() } else { 3 }
  let mut first_located : String? = None
  for i = 0; i < limit; i = i + 1 {
    let sig = weak_items[i]
    let href = compare_href(doc, sig.compare_index)
    if first_located is None {
      first_located = href
    }
    write_open_item(
      buf,
      href,
      "\{sig.criterion_name}: \{sig.verdict_rating.raw_label()}",
      state,
    )
  }
  if weak_items.length() > 3 {
    let more_href = match compare_href(doc, weak_items[3].compare_index) {
      Some(h) => Some(h)
      None => first_located
    }
    write_open_more(buf, more_href, weak_items.length() - 3)
  }
  match uncritical_href {
    Some(h) =>
      write_open_item(
        buf,
        Some(h),
        "Every criterion rates the recommended option highest",
        state,
      )
    None => ()
  }
  buf.write_string("</ul></div>")
}

///|
fn render_open_unknowns(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  state : RenderState,
) -> Unit {
  let text_items = doc.unknown_items
  let cell_count = doc.audit.unknown_cell_count
  let total = text_items.length() + cell_count
  if total == 0 {
    buf.write_string(
      "<div class=\"ev-open ev-open-unknowns ev-open-none\"><p class=\"ev-open-title\"><span>No unknowns recorded</span></p></div>",
    )
    return
  }
  buf.write_string(
    "<div class=\"ev-open ev-open-unknowns\"><p class=\"ev-open-title\"><span>Unknowns</span><span class=\"ev-open-count\">",
  )
  buf.write_string(total.to_string())
  buf.write_string("</span></p><ul class=\"ev-open-list\">")

  let limit = if text_items.length() < 3 { text_items.length() } else { 3 }
  let mut first_located : String? = None
  for i = 0; i < limit; i = i + 1 {
    let href = locate_href(doc, text_items[i])
    if first_located is None {
      first_located = href
    }
    write_open_item(buf, href, text_items[i], state)
  }
  if cell_count > 0 {
    let label = if cell_count == 1 {
      "1 cell rated ? in the comparison"
    } else {
      "\{cell_count} cells rated ? in the comparison"
    }
    write_open_item(buf, first_unknown_compare_href(doc), label, state)
  }
  if text_items.length() > 3 {
    let more_href = resolve_more_href(doc, text_items[3], first_located)
    write_open_more(buf, more_href, text_items.length() - 3)
  }
  buf.write_string("</ul></div>")
}

///|
fn render_header(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  expand_all : Bool,
  state : RenderState,
) -> Unit {
  let (state_cls, state_note) = effect_class_and_note(doc.frontmatter.status)
  buf.write_string("<header class=\"ev-lineage ")
  buf.write_string(state_cls)
  buf.write_string("\">")
  render_header_node(buf, doc, state_note)
  render_header_incoming(buf, doc.frontmatter, expand_all, state)
  buf.write_string("<div class=\"ev-out\">")
  render_open_revisit(buf, doc, state)
  render_open_weak(buf, doc, state)
  render_open_unknowns(buf, doc, state)
  buf.write_string("</div></header>")
}

///|
fn part_anchor_id(part : @outline.DocPart) -> String {
  if part.promoted_h3 > 0 {
    heading_anchor_id(part.section_index, part.promoted_h3)
  } else {
    section_anchor_id(part.section_index)
  }
}

///|
fn write_part_heading_plain(
  buf : StringBuilder,
  part : @outline.DocPart,
) -> Unit {
  if part.heading.is_empty() {
    write_escaped_text(buf, part.heading_text)
  } else {
    render_inlines_plain_text(buf, part.heading)
  }
}

///|
fn render_index(
  buf : StringBuilder,
  doc : @ir.DocumentIR,
  parts : Array[@outline.DocPart],
  has_generated_related : Bool,
  expand_all : Bool,
) -> Unit {
  buf.write_string("<nav class=\"ev-index\" aria-label=\"Sections\"><ol>")
  for part in parts {
    buf.write_string("<li><a class=\"ev-index-link\" href=\"#")
    buf.write_string(part_anchor_id(part))
    buf.write_string("\">")
    write_part_heading_plain(buf, part)
    buf.write_string("</a>")
    if part.kind != @ir.SectionKind::Consequences {
      let sec = doc.sections[part.section_index - 1]
      let h3s = collect_part_h3s(sec.blocks, part)
      if h3s.length() >= 2 {
        let unit = if part.kind == @ir.SectionKind::Decision {
          "clauses"
        } else {
          "subsections"
        }
        if expand_all {
          buf.write_string("<details class=\"ev-index-more\" open><summary>")
        } else {
          buf.write_string("<details class=\"ev-index-more\"><summary>")
        }
        buf.write_string(h3s.length().to_string())
        buf.write_char(' ')
        buf.write_string(unit)
        buf.write_string("</summary><ol>")
        for h in h3s {
          buf.write_string("<li><a href=\"#")
          buf.write_string(h.anchor_id)
          buf.write_string("\">")
          if h.inlines.is_empty() {
            write_escaped_text(buf, h.raw_text)
          } else {
            render_inlines_plain_text(buf, h.inlines)
          }
          buf.write_string("</a></li>")
        }
        buf.write_string("</ol></details>")
      }
    }
    buf.write_string("</li>")
  }
  if has_generated_related {
    buf.write_string(
      "<li><a class=\"ev-index-link\" href=\"#ev-related\">Related ADRs</a></li>",
    )
  }
  if !doc.frontmatter.extra_fields.is_empty() {
    buf.write_string(
      "<li><a class=\"ev-index-link\" href=\"#ev-other-frontmatter\">Other frontmatter</a></li>",
    )
  }
  buf.write_string("</ol></nav>")
}
